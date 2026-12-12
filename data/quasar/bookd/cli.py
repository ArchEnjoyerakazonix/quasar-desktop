#!/usr/bin/env python3
import sys
import os
import json
import time
import argparse
import contextlib
import subprocess
from pathlib import Path

# Add project root to path
PROJECT_ROOT = Path(__file__).resolve().parent
sys.path.insert(0, str(PROJECT_ROOT))

import dbus
import fcntl
from config import DAEMON_PID_PATH, DB_PATH, LOG_PATH

_lock_fp = None

def acquire_daemon_lock() -> bool:
    global _lock_fp
    lock_path = DAEMON_PID_PATH.parent / "daemon.lock"
    lock_path.parent.mkdir(parents=True, exist_ok=True)
    try:
        _lock_fp = open(lock_path, "w")
        fcntl.flock(_lock_fp, fcntl.LOCK_EX | fcntl.LOCK_NB)
        return True
    except (IOError, OSError):
        return False

BUS_NAME = "org.mpris.MediaPlayer2.bookd"
OBJ_PATH = "/org/mpris/MediaPlayer2"
INTF_PLAYER = "org.mpris.MediaPlayer2.Player"
INTF_BOOKD = "org.bookd.Daemon"
INTF_PROPS = "org.freedesktop.DBus.Properties"

def get_dbus_proxy():
    try:
        bus = dbus.SessionBus()
        obj = bus.get_object(BUS_NAME, OBJ_PATH)
        return bus, obj
    except Exception:
        return None, None

def format_time(seconds: float) -> str:
    m = int(seconds) // 60
    s = int(seconds) % 60
    return f"{m:02d}:{s:02d}"

def render_progress_bar(pos: float, dur: float, width: int = 32) -> str:
    if dur <= 0:
        return "░" * width
    pct = min(1.0, max(0.0, pos / dur))
    filled = int(width * pct)
    empty = width - filled
    return "█" * filled + "░" * empty

def _live_daemon_pid() -> int | None:
    if not DAEMON_PID_PATH.exists():
        return None
    try:
        pid = int(DAEMON_PID_PATH.read_text().strip())
        if pid == os.getpid():
            return None
        os.kill(pid, 0)
        proc_cmd = Path(f"/proc/{pid}/cmdline")
        if proc_cmd.exists():
            cmd = proc_cmd.read_bytes().decode(errors="ignore")
            if "bookd" not in cmd and "cli.py" not in cmd:
                raise ProcessLookupError("stale pid reused by another process")
        return pid
    except (OSError, ValueError):
        DAEMON_PID_PATH.unlink(missing_ok=True)
        return None


def cmd_daemon(foreground: bool = False):
    if foreground:
        if not acquire_daemon_lock():
            print("bookd daemon is already running (locked)")
            return
        live_pid = _live_daemon_pid()
        if live_pid is not None:
            print(f"bookd daemon is already running (pid {live_pid})")
            return
        from engine import BookdEngine
        print("[bookd] starting daemon in foreground...")
        engine = BookdEngine()
        engine.start()
    else:
        live_pid = _live_daemon_pid()
        if live_pid is not None:
            print(f"bookd daemon is already running (pid {live_pid})")
            return
        # Spawn detached
        log_f = open(LOG_PATH, "a")
        cmd = [sys.executable, str(PROJECT_ROOT / "cli.py"), "daemon", "--foreground"]
        p = subprocess.Popen(
            cmd,
            stdout=log_f,
            stderr=log_f,
            stdin=subprocess.DEVNULL,
            start_new_session=True,
            close_fds=True
        )
        print(f"bookd daemon launched in background (pid {p.pid})")
        print(f"logs: {LOG_PATH}")

def cmd_stop():
    _, obj = get_dbus_proxy()
    if obj:
        try:
            mpris = dbus.Interface(obj, "org.mpris.MediaPlayer2")
            mpris.Quit()
            print("bookd daemon stopped via dbus")
            return
        except Exception:
            pass

    live_pid = _live_daemon_pid()
    if live_pid is not None:
        try:
            os.kill(live_pid, 15)
            print(f"bookd process {live_pid} terminated")
            DAEMON_PID_PATH.unlink(missing_ok=True)
            return
        except OSError as e:
            print(f"error stopping process: {e}")
    else:
        print("bookd is not running")

def ensure_daemon():
    _, obj = get_dbus_proxy()
    if not obj:
        if _live_daemon_pid() is not None:
            for _ in range(25):
                time.sleep(0.1)
                _, obj = get_dbus_proxy()
                if obj:
                    return obj
        print("starting bookd daemon...")
        cmd_daemon(foreground=False)
        for _ in range(30):
            time.sleep(0.1)
            _, obj = get_dbus_proxy()
            if obj:
                break
    return obj

def cmd_status():
    _, obj = get_dbus_proxy()
    if not obj:
        print("\033[90m╭─────────────────────────────────────────────────────────────╮\033[0m")
        print("\033[90m│\033[0m  \033[35m📖 bookd\033[0m — аудиокнижный демон \033[31m[остановлен]\033[0m                \033[90m│\033[0m")
        print("\033[90m│\033[0m  запусти: \033[36mbookd play\033[0m или \033[36mbookd daemon\033[0m                          \033[90m│\033[0m")
        print("\033[90m╰─────────────────────────────────────────────────────────────╯\033[0m")
        return

    try:
        bookd_intf = dbus.Interface(obj, INTF_BOOKD)
        status_json = str(bookd_intf.GetStatusJson())
        data = json.loads(status_json)
    except Exception as e:
        print(f"failed to query daemon status: {e}")
        return

    st = data.get("status", "unknown").upper()
    st_color = "\033[32m" if st == "PLAYING" else ("\033[33m" if st == "PAUSED" else "\033[90m")
    icon = "▶" if st == "PLAYING" else ("⏸" if st == "PAUSED" else "⏹")
    title = data.get("title", "Без названия")
    pos = data.get("position", 0.0)
    dur = data.get("duration", 0.0)
    speed = data.get("speed", 1.0)
    chap = data.get("chapter", 1)
    bar = render_progress_bar(pos, dur, width=36)
    pct = (pos / dur * 100.0) if dur > 0 else 0.0
    sleep = data.get("sleep_timer", {})

    print("\033[35m╭───────────────────────────────────────────────────────────────────╮\033[0m")
    print(f"\033[35m│\033[0m  \033[1;36m📖 ПРЕПОДОБНЫЙ ГУ\033[0m • \033[90mГлава {chap}\033[0m")
    print(f"\033[35m│\033[0m  \033[1m{title[:60]}\033[0m")
    print(f"\033[35m│\033[0m  {st_color}[{icon} {st}]\033[0m {format_time(pos)} / {format_time(dur)} ({pct:.1f}%) • \033[33m{speed:.2f}x\033[0m")
    print(f"\033[35m│\033[0m  \033[36m[{bar}]\033[0m")
    if sleep.get("active"):
        if sleep.get("after_chapter"):
            print("\033[35m│\033[0m  \033[34m⏱ таймер сна: авто-остановка после текущей главы\033[0m")
        else:
            rem = sleep.get("remaining_seconds", 0)
            print(f"\033[35m│\033[0m  \033[34m⏱ таймер сна: остановка через {rem // 60}м {rem % 60}с\033[0m")
    else:
        print("\033[35m│\033[0m  \033[90m⏱ таймер сна: выключен (bookd sleep <мин>)\033[0m")
    print("\033[35m╰───────────────────────────────────────────────────────────────────╯\033[0m")

def main():
    parser = argparse.ArgumentParser(description="bookd — специализированный аудиокнижный демон для hyprland & quasar")
    sub = parser.add_subparsers(dest="command")

    # daemon
    p_daemon = sub.add_parser("daemon", help="запуск фонового демона")
    p_daemon.add_argument("--foreground", "-f", action="store_true", help="запуск в текущем терминале")

    # playback controls
    sub.add_parser("play", help="возобновить воспроизведение")
    sub.add_parser("pause", help="поставить на паузу")
    sub.add_parser("toggle", help="переключить паузу / воспроизведение")
    sub.add_parser("next", help="следующая глава")
    sub.add_parser("prev", help="предыдущая глава / рестарт главы")
    sub.add_parser("stop", help="остановить демон")
    sub.add_parser("restart", help="перезапустить демон")
    sub.add_parser("status", help="подробный статус воспроизведения")

    # seek
    p_seek = sub.add_parser("seek", help="перемотка (например: +30, -10 или точные секунды)")
    p_seek.add_argument("offset", type=str, help="+30, -10, 300")

    # jump
    p_jump = sub.add_parser("jump", help="перейти к конкретной главе")
    p_jump.add_argument("chapter", type=int, help="номер главы (например: 541)")

    # speed
    p_speed = sub.add_parser("speed", help="установить скорость воспроизведения (1.0, 1.25, 1.5)")
    p_speed.add_argument("rate", type=float, help="множитель скорости")

    # volume
    p_vol = sub.add_parser("volume", help="установить громкость (0-100)")
    p_vol.add_argument("level", type=float, help="громкость в процентах (0-100)")

    # sleep
    p_sleep = sub.add_parser("sleep", help="таймер сна (минуты, 'chapter' или 'off')")
    p_sleep.add_argument("duration", type=str, help="число минут, 'chapter' или 'off'")

    # bookmarks
    p_bm = sub.add_parser("bookmark", help="сохранить закладку на текущем месте")
    p_bm.add_argument("note", nargs="*", default=[], help="текст заметки")
    sub.add_parser("bookmarks", help="список всех закладок")

    # json helpers for quickshell / quasar
    sub.add_parser("json-status", help="вывод статуса в формате json")
    p_cat = sub.add_parser("catalog-json", help="вывод каталога глав в json")
    p_cat.add_argument("--query", "-q", default="", help="поисковый запрос")
    p_cat.add_argument("--filter", "-f", default="all", help="фильтр: all, unread, bookmarks")

    p_range = sub.add_parser("set-range", help="выбрать диапазон глав")
    p_range.add_argument("start_ch", type=int, help="начальная глава")
    p_range.add_argument("end_ch", type=int, help="конечная глава")

    p_tog = sub.add_parser("toggle-chapter", help="переключить чекбокс главы")
    p_tog.add_argument("chapter", type=int, help="номер главы")

    p_mode = sub.add_parser("set-mode", help="установить режим воспроизведения")
    p_mode.add_argument("mode", choices=["sequential", "single", "stop"], help="sequential, single, stop")

    p_dir = sub.add_parser("set-dir", help="сменить папку с аудиокнигами")
    p_dir.add_argument("path", type=str, help="путь к директории")

    args = parser.parse_args()

    if not args.command or args.command == "status":
        cmd_status()
        return

    if args.command == "daemon":
        cmd_daemon(args.foreground)
        return

    if args.command == "stop":
        cmd_stop()
        return

    if args.command == "restart":
        cmd_stop()
        time.sleep(0.5)
        cmd_daemon(foreground=False)
        return

    # Machine-readable commands must emit only JSON on stdout, including
    # when ensure_daemon starts a service and prints diagnostics.
    if args.command == "json-status":
        # Passive polling must not start a player for an unconfigured library.
        try:
            bus = dbus.SessionBus()
            if not bus.name_has_owner(BUS_NAME):
                print("{}")
                return
            obj = bus.get_object(BUS_NAME, OBJ_PATH)
        except dbus.DBusException:
            print("{}")
            return
    elif args.command == "catalog-json":
        with contextlib.redirect_stdout(sys.stderr):
            obj = ensure_daemon()
    else:
        obj = ensure_daemon()
    if not obj:
        print("error: unable to connect to bookd daemon", file=sys.stderr)
        sys.exit(1)

    player_intf = dbus.Interface(obj, INTF_PLAYER)
    bookd_intf = dbus.Interface(obj, INTF_BOOKD)

    if args.command == "play":
        player_intf.Play()
        cmd_status()
    elif args.command == "pause":
        player_intf.Pause()
        cmd_status()
    elif args.command == "toggle":
        player_intf.PlayPause()
        cmd_status()
    elif args.command == "next":
        player_intf.Next()
        time.sleep(0.1)
        cmd_status()
    elif args.command == "prev":
        player_intf.Previous()
        time.sleep(0.1)
        cmd_status()
    elif args.command == "seek":
        val_str = args.offset.strip()
        if val_str.startswith("+") or val_str.startswith("-"):
            sec = float(val_str)
            player_intf.Seek(dbus.Int64(int(sec * 1_000_000)))
        else:
            sec = float(val_str)
            player_intf.SetPosition(dbus.ObjectPath("/org/mpris/MediaPlayer2/Track/0"), dbus.Int64(int(sec * 1_000_000)))
        time.sleep(0.1)
        cmd_status()
    elif args.command == "jump":
        res = bookd_intf.JumpChapter(args.chapter)
        if res:
            print(f"перешли на главу {args.chapter}")
            time.sleep(0.1)
            cmd_status()
        else:
            print(f"ошибка: глава {args.chapter} не найдена на диске")
    elif args.command == "speed":
        bookd_intf.SetSpeed(args.rate)
        print(f"скорость воспроизведения установлена на {args.rate:.2f}x")
    elif args.command == "volume":
        vol = max(0.0, min(100.0, float(args.level)))
        props_intf = dbus.Interface(obj, "org.freedesktop.DBus.Properties")
        props_intf.Set(INTF_PLAYER, "Volume", dbus.Double(vol / 100.0))
        print(f"громкость установлена на {round(vol)}%")
    elif args.command == "sleep":
        dur_str = args.duration.lower().strip()
        if dur_str in ("off", "cancel", "0"):
            bookd_intf.CancelSleepTimer()
            print("таймер сна отменен")
        elif dur_str in ("chapter", "ch", "глава"):
            bookd_intf.SetSleepTimer(0, True)
            print("таймер сна включен: остановка после окончания текущей главы")
        else:
            try:
                mins = float(dur_str)
                secs = int(mins * 60)
                bookd_intf.SetSleepTimer(secs, False)
                print(f"таймер сна установлен на {mins:g} мин (с плавным затуханием в конце)")
            except ValueError:
                print(f"неизвестный формат таймера: {args.duration}")
    elif args.command == "bookmark":
        note = " ".join(args.note)
        bm_id = bookd_intf.AddBookmark(note)
        print(f"закладка #{bm_id} сохранена")
    elif args.command == "bookmarks":
        import db
        db.init_db()
        book = db.get_active_book()
        if book:
            bms = db.get_bookmarks(book["id"])
            if not bms:
                print("закладок пока нет (создать: bookd bookmark <заметка>)")
            for b in bms:
                dt = time.strftime("%Y-%m-%d %H:%M", time.localtime(b["created_at"]))
                print(f"#{b['id']} • Глава {b['chapter_num']} [{format_time(b['position_sec'])}] — {b['note'] or 'без заметки'} ({dt})")
    elif args.command == "json-status":
        print(bookd_intf.GetStatusJson())
    elif args.command == "catalog-json":
        print(bookd_intf.GetCatalogJson(args.query, args.filter))
    elif args.command == "set-range":
        res = bookd_intf.SetRange(args.start_ch, args.end_ch)
        print("ok" if res else "error")
    elif args.command == "toggle-chapter":
        res = bookd_intf.ToggleChapter(args.chapter)
        print("ok" if res else "error")
    elif args.command == "set-mode":
        res = bookd_intf.SetPlaybackMode(args.mode)
        print("ok" if res else "error")
    elif args.command == "set-dir":
        res = bookd_intf.SetAudioDir(args.path)
        print("ok" if res else "error")

if __name__ == "__main__":
    main()
