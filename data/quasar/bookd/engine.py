import os
import time
import threading
from pathlib import Path
from typing import Dict, Any, Optional

import dbus
import dbus.service
import dbus.mainloop.glib
from gi.repository import GLib

import db
from config import (
    DEFAULT_AUDIOBOOK_DIR,
    DEFAULT_EPUB_PATH,
    DEFAULT_ARTIST,
    DEFAULT_ALBUM,
    AUTOSAVE_INTERVAL_SEC,
    DEFAULT_SPEED,
    DAEMON_PID_PATH,
)
from library import AudiobookLibrary
from mpv_controller import MpvController
from sleep_timer import SleepTimer
from mpris import BookdMprisService

class BookdEngine:
    def __init__(self, audio_dir: Path = DEFAULT_AUDIOBOOK_DIR, epub_path: Path = DEFAULT_EPUB_PATH):
        db.init_db()

        self.library = AudiobookLibrary(audio_dir, epub_path)
        self.mpv = MpvController()
        self.sleep_timer = SleepTimer(self.mpv, on_sleep_callback=self._on_sleep_triggered)
        
        # Register or get book from db
        cover_url = self.library.get_cover_url()
        self.book_id = db.get_or_create_book(
            path=str(audio_dir.resolve()),
            title=DEFAULT_ALBUM,
            author=DEFAULT_ARTIST,
            cover_url=cover_url,
        )

        book_info = db.get_book(self.book_id)
        self.current_chapter = book_info["current_chapter"] if book_info else 1

        # Playback speed and volume settings
        saved_speed = db.get_setting("speed", str(DEFAULT_SPEED))
        self.target_speed = float(saved_speed) if saved_speed else 1.0
        saved_volume = db.get_setting("volume", "100")
        try:
            self.target_volume = max(0.0, min(100.0, float(saved_volume))) if saved_volume is not None else 100.0
        except (TypeError, ValueError):
            self.target_volume = 100.0

        # Queue and playback mode: sequential | single | stop
        self.playback_mode = "sequential"
        self.active_queue = None  # None means all available chapters

        # Autosave tracking
        self.last_save_time = 0.0

        # Wire mpv callbacks
        self.mpv.on_eof_callback = self._on_mpv_eof
        self.mpv.on_pos_update_callback = self._on_pos_update
        self.mpv.on_pause_change_callback = self._on_pause_change
        self.mpv.on_duration_change_callback = self._on_duration_change

        # DBus MPRIS2 setup
        dbus.mainloop.glib.DBusGMainLoop(set_as_default=True)
        self.session_bus = dbus.SessionBus()
        self.mpris = BookdMprisService(self.session_bus, self)

        self.glib_loop = GLib.MainLoop()

    def start(self):
        """Start mpv and load initial chapter."""
        # Write PID file
        DAEMON_PID_PATH.write_text(str(os.getpid()))

        self.mpv.start_mpv()
        self.mpv.set_speed(self.target_speed)
        self.mpv.set_volume(self.target_volume)

        # Restore last saved progress
        prog = db.get_chapter_progress(self.book_id, self.current_chapter)
        start_pos = prog.get("position_sec", 0.0)

        chap_file = self.library.get_chapter_file(self.current_chapter)
        if chap_file:
            print(f"[bookd] loading chapter {self.current_chapter} at {start_pos:.1f}s ({chap_file.name})")
            self.mpv.load_file(chap_file, start_pos=start_pos, pause=True)

        # Notify initial MPRIS state
        self._notify_mpris_state()

        try:
            self.glib_loop.run()
        except (KeyboardInterrupt, SystemExit):
            self.stop()

    def stop(self):
        """Save progress and cleanly shutdown."""
        self._save_current_progress()
        self.sleep_timer.cancel()
        self.mpv.close()
        if DAEMON_PID_PATH.exists():
            try:
                DAEMON_PID_PATH.unlink()
            except OSError:
                pass
        if self.glib_loop.is_running():
            self.glib_loop.quit()

    def get_current_title(self) -> str:
        return self.library.get_chapter_title(self.current_chapter)

    def jump_chapter(self, chapter_num: int) -> bool:
        """Switch to a specific chapter."""
        chap_file = self.library.get_chapter_file(chapter_num)
        if not chap_file:
            print(f"[bookd] chapter {chapter_num} file not found!")
            return False

        # Save old chapter progress
        self._save_current_progress()

        self.current_chapter = chapter_num
        db.set_current_chapter(self.book_id, self.current_chapter)

        # Check saved progress for new chapter
        prog = db.get_chapter_progress(self.book_id, self.current_chapter)
        pos = prog.get("position_sec", 0.0)
        # If chapter was marked completed, restart from 0
        if prog.get("is_completed", 0) == 1:
            pos = 0.0

        was_playing = (self.mpv.is_loaded and not self.mpv.is_paused)
        self.mpv.load_file(chap_file, start_pos=pos, pause=not was_playing)
        self._notify_mpris_state()
        return True

    def next_chapter(self) -> bool:
        avail = self.library.list_available_chapters()
        if not avail:
            return False
        next_candidates = [c for c in avail if c > self.current_chapter]
        if next_candidates:
            return self.jump_chapter(next_candidates[0])
        return False

    def prev_chapter(self) -> bool:
        if self.mpv.time_pos > 5.0:
            # Restart current chapter
            self.mpv.seek_absolute(0.0)
            return True
        avail = self.library.list_available_chapters()
        prev_candidates = [c for c in avail if c < self.current_chapter]
        if prev_candidates:
            return self.jump_chapter(prev_candidates[-1])
        return False

    def set_speed(self, speed: float):
        self.target_speed = speed
        self.mpv.set_speed(speed)
        db.set_setting("speed", str(speed))
        self.mpris.notify_properties_changed({"Rate": speed})

    def set_volume(self, volume: float):
        """Set and persist playback volume (0-100)."""
        volume = max(0.0, min(100.0, float(volume)))
        self.target_volume = volume
        self.mpv.set_volume(volume)
        db.set_setting("volume", str(volume))
        self.mpris.notify_properties_changed({"Volume": volume / 100.0})

    def add_bookmark(self, note: str = "") -> int:
        return db.add_bookmark(self.book_id, self.current_chapter, self.mpv.time_pos, note)

    def set_playback_mode(self, mode: str) -> bool:
        """sequential | single | stop"""
        valid_modes = ["sequential", "single", "stop"]
        if mode in valid_modes:
            self.playback_mode = mode
            return True
        return False

    def set_range(self, start_ch: int, end_ch: int) -> bool:
        """Set active playback queue to a specific chapter range and jump to start chapter."""
        if start_ch > end_ch:
            start_ch, end_ch = end_ch, start_ch
        available = set(self.library.list_available_chapters())
        selected = [ch for ch in range(start_ch, end_ch + 1) if ch in available]
        self.active_queue = selected if selected else None
        if selected:
            self.jump_chapter(start_ch)
        return True

    def toggle_queue_item(self, chapter_num: int) -> bool:
        """Toggle inclusion of a chapter in active playback queue."""
        available = self.library.list_available_chapters()
        if self.active_queue is None:
            self.active_queue = list(available)
        if chapter_num in self.active_queue:
            self.active_queue.remove(chapter_num)
        else:
            self.active_queue.append(chapter_num)
            self.active_queue.sort()
        return True

    def set_audio_dir(self, dir_path: str) -> bool:
        """Change active audio directory and reload library."""
        p = Path(dir_path).expanduser().resolve()
        if not p.is_dir():
            return False
        self._save_current_progress()
        self.library = AudiobookLibrary(p, DEFAULT_EPUB_PATH)
        cover_url = self.library.get_cover_url()
        self.book_id = db.get_or_create_book(
            path=str(p),
            title=p.name.replace("_", " "),
            author=DEFAULT_ARTIST,
            cover_url=cover_url,
        )
        book_info = db.get_book(self.book_id)
        self.current_chapter = book_info["current_chapter"] if book_info else 1
        self.active_queue = None
        available = self.library.list_available_chapters()
        if available:
            if self.current_chapter not in available:
                self.current_chapter = available[0]
            self.jump_chapter(self.current_chapter)
        return True

    def get_catalog(self, query: str = "", filter_type: str = "all") -> list:
        """Return catalog of chapters with search, filter, and queue state."""
        chapters = self.library.list_available_chapters()
        all_progress = db.get_all_progress(self.book_id)
        bookmarked = db.get_bookmarked_chapters(self.book_id)
        q = query.lower().strip()

        result = []
        for ch in chapters:
            title = self.library.get_chapter_title(ch)
            f = self.library.get_chapter_file(ch)
            prog = all_progress.get(ch, {})
            pos = prog.get("position_sec", 0.0)
            dur = prog.get("duration_sec", 0.0)
            is_comp = bool(prog.get("is_completed", 0))
            has_bkm = (ch in bookmarked)

            if dur <= 0.0 and f and f.exists():
                size = f.stat().st_size
                dur = size / 6000.0  # rough ~48kbps estimate

            # Filters
            if filter_type == "unread" and is_comp:
                continue
            if filter_type == "bookmarks" and not has_bkm:
                continue

            # Query match
            if q:
                match_num = str(ch) == q or f" {ch}" in q or q in str(ch)
                match_title = q in title.lower()
                if not (match_num or match_title):
                    continue

            dur_m = int(dur // 60)
            dur_s = int(dur % 60)
            dur_str = f"{dur_m:02d}:{dur_s:02d}"

            is_checked = (ch in self.active_queue) if self.active_queue is not None else True
            result.append({
                "chapter": ch,
                "title": title,
                "filename": f.name if f else f"Chapter_{ch}.mp3",
                "duration_sec": round(dur, 1),
                "duration_str": dur_str,
                "is_checked": is_checked,
                "is_playing": (ch == self.current_chapter),
                "is_completed": is_comp,
                "has_bookmark": has_bkm,
                "position_sec": round(pos, 1),
            })
        return result

    def get_status_dict(self) -> Dict[str, Any]:
        timer_status = self.sleep_timer.get_status()
        status_str = "playing" if (self.mpv.is_loaded and not self.mpv.is_paused) else \
                     ("paused" if self.mpv.is_loaded else "stopped")
        queue_len = len(self.active_queue) if self.active_queue is not None else len(self.library.list_available_chapters())
        return {
            "status": status_str,
            "book_id": self.book_id,
            "chapter": self.current_chapter,
            "title": self.get_current_title(),
            "position": round(self.mpv.time_pos, 2),
            "duration": round(self.mpv.duration, 2),
            "speed": self.mpv.speed,
            "volume": self.mpv.volume,
            "cover_url": self.library.get_cover_url(),
            "sleep_timer": timer_status,
            "playback_mode": self.playback_mode,
            "directory": str(self.library.audio_dir.resolve()),
            "queue_count": queue_len,
        }

    # =========================================================================
    # Internal Handlers
    # =========================================================================

    def _save_current_progress(self):
        if self.mpv.is_loaded and (self.mpv.time_pos > 0 or self.mpv.duration > 0):
            db.save_chapter_progress(
                self.book_id,
                self.current_chapter,
                self.mpv.time_pos,
                self.mpv.duration
            )

    def _on_pos_update(self, pos: float, dur: float):
        now = time.time()
        if now - self.last_save_time >= AUTOSAVE_INTERVAL_SEC:
            self.last_save_time = now
            self._save_current_progress()

    def _on_pause_change(self, is_paused: bool):
        self._save_current_progress()
        status = "Paused" if is_paused else "Playing"
        self.mpris.notify_properties_changed({"PlaybackStatus": status})

    def _on_duration_change(self, dur: float):
        self._notify_mpris_state()

    def _on_mpv_eof(self):
        """Gapless auto-advance, loop single file, or trigger chapter-based sleep."""
        print(f"[bookd] chapter {self.current_chapter} ended naturally.")
        # Mark completed
        db.save_chapter_progress(self.book_id, self.current_chapter, self.mpv.duration, self.mpv.duration)

        # Check sleep timer
        if self.sleep_timer.is_active and self.sleep_timer.after_chapter:
            self.sleep_timer.on_chapter_end()
            return

        if self.playback_mode == "single":
            print(f"[bookd] single file loop mode: replaying chapter {self.current_chapter}")
            self.mpv.seek_absolute(0.0)
            self.mpv.play()
            return

        if self.playback_mode == "stop":
            print(f"[bookd] stop mode: playback finished after chapter {self.current_chapter}")
            self.mpv.pause()
            return

        # Sequential mode: check queue
        available = self.library.list_available_chapters()
        queue = self.active_queue if self.active_queue is not None else available
        
        next_num = None
        if queue:
            # Find next item in queue after current_chapter
            future_items = [ch for ch in queue if ch > self.current_chapter]
            if future_items:
                next_num = future_items[0]
            elif self.current_chapter not in queue and queue:
                next_num = queue[0]

        if next_num is not None:
            chap_file = self.library.get_chapter_file(next_num)
            if chap_file:
                print(f"[bookd] auto-advancing to queued chapter {next_num} ({chap_file.name})")
                self.current_chapter = next_num
                db.set_current_chapter(self.book_id, self.current_chapter)
                self.mpv.load_file(chap_file, start_pos=0.0, pause=False)
                self._notify_mpris_state()
                return

        print(f"[bookd] no further chapters in queue or ready on disk, pausing.")
        self.mpv.pause()

    def _on_sleep_triggered(self):
        print("[bookd] sleep timer triggered, stopping playback.")
        self.mpv.pause()
        self._save_current_progress()

    def _notify_mpris_state(self):
        dur_us = int(self.mpv.duration * 1_000_000)
        status = "Playing" if (self.mpv.is_loaded and not self.mpv.is_paused) else \
                 ("Paused" if self.mpv.is_loaded else "Stopped")
        file_path = self.library.get_chapter_file(self.current_chapter)
        url_str = f"file://{file_path.resolve()}" if file_path else ""
        meta = {
            "mpris:trackid": dbus.ObjectPath(f"/org/mpris/MediaPlayer2/Track/{self.current_chapter}"),
            "mpris:length": dbus.Int64(dur_us),
            "mpris:artUrl": dbus.String(self.library.get_cover_url()),
            "xesam:title": dbus.String(self.get_current_title()),
            "xesam:artist": dbus.Array([DEFAULT_ARTIST], signature="s"),
            "xesam:album": dbus.String(DEFAULT_ALBUM),
            "xesam:url": dbus.String(url_str),
        }
        self.mpris.notify_properties_changed({
            "PlaybackStatus": status,
            "Metadata": meta,
            "Rate": self.mpv.speed,
        })
