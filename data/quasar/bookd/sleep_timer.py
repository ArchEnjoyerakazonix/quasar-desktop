import threading
import time
from typing import Optional, Callable
from config import FADEOUT_DURATION_SEC

class SleepTimer:
    def __init__(self, mpv_ctrl, on_sleep_callback: Callable[[], None]):
        self.mpv = mpv_ctrl
        self.on_sleep_callback = on_sleep_callback
        self.lock = threading.Lock()
        
        self.remaining_seconds: float = 0.0
        self.total_seconds: float = 0.0
        self.after_chapter: bool = False
        self.is_active: bool = False
        
        self.initial_volume: float = 100.0
        self._fadeout_started: bool = False
        
        self._ticker_thread: Optional[threading.Thread] = None
        self._stop_event = threading.Event()

    def set_timer(self, seconds: float, after_chapter: bool = False):
        """Set or reset sleep timer."""
        with self.lock:
            self.total_seconds = float(seconds)
            self.remaining_seconds = float(seconds)
            self.after_chapter = after_chapter
            self.is_active = True
            self._fadeout_started = False
            self.initial_volume = self.mpv.volume or 100.0

            if self._ticker_thread is None or not self._ticker_thread.is_alive():
                self._stop_event.clear()
                self._ticker_thread = threading.Thread(target=self._run_ticker, daemon=True)
                self._ticker_thread.start()

    def cancel(self):
        """Cancel sleep timer and restore volume."""
        with self.lock:
            self.is_active = False
            self.remaining_seconds = 0.0
            self.after_chapter = False
            if self._fadeout_started:
                self.mpv.set_volume(self.initial_volume)
                self._fadeout_started = False

    def on_chapter_end(self):
        """Called when a chapter reaches EOF."""
        with self.lock:
            if self.is_active and self.after_chapter:
                self.is_active = False
                self.on_sleep_callback()

    def get_status(self) -> dict:
        with self.lock:
            return {
                "active": self.is_active,
                "remaining_seconds": int(self.remaining_seconds),
                "after_chapter": self.after_chapter,
            }

    def _run_ticker(self):
        while not self._stop_event.is_set():
            time.sleep(1.0)
            with self.lock:
                if not self.is_active:
                    continue
                if self.after_chapter:
                    # Timer depends solely on chapter ending
                    continue

                self.remaining_seconds -= 1.0

                # Check if we should start fading out
                if self.remaining_seconds <= FADEOUT_DURATION_SEC and not self._fadeout_started:
                    self._fadeout_started = True

                if self._fadeout_started:
                    # Gradual volume decay
                    ratio = max(0.0, self.remaining_seconds / FADEOUT_DURATION_SEC)
                    new_vol = self.initial_volume * ratio
                    self.mpv.set_volume(new_vol)

                if self.remaining_seconds <= 0.0:
                    self.is_active = False
                    self._fadeout_started = False
                    self.mpv.set_volume(self.initial_volume)
                    self.on_sleep_callback()
