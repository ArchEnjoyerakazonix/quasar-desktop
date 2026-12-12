import os
from pathlib import Path

# Paths
HOME = Path.home()
DATA_DIR = HOME / ".local" / "share" / "bookd"
STATE_DIR = HOME / ".local" / "state" / "bookd"
CACHE_DIR = HOME / ".cache" / "bookd"

DATA_DIR.mkdir(parents=True, exist_ok=True)
STATE_DIR.mkdir(parents=True, exist_ok=True)
CACHE_DIR.mkdir(parents=True, exist_ok=True)

DB_PATH = DATA_DIR / "bookd.db"
MPV_SOCK_PATH = STATE_DIR / "mpv.sock"
DAEMON_PID_PATH = STATE_DIR / "daemon.pid"
LOG_PATH = STATE_DIR / "bookd.log"

# Default library
DEFAULT_AUDIOBOOK_DIR = HOME / "Music" / "Audiobooks"
DEFAULT_EPUB_PATH = HOME / "Books" / "book.epub"

# Audio & Playback defaults
DEFAULT_SPEED = 1.0
FADEOUT_DURATION_SEC = 25.0
SEEK_STEP_SEC = 10.0
BIG_SEEK_STEP_SEC = 60.0
AUTOSAVE_INTERVAL_SEC = 2.0

# MPRIS Metadata defaults
DEFAULT_ARTIST = "Unknown artist"
DEFAULT_ALBUM = "Audiobook"
