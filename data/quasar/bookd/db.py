import sqlite3
import time
from typing import Optional, Dict, Any, List
from config import DB_PATH

def get_connection() -> sqlite3.Connection:
    conn = sqlite3.connect(str(DB_PATH), timeout=10.0)
    conn.row_factory = sqlite3.Row
    return conn

def init_db():
    with get_connection() as conn:
        conn.execute("""
            CREATE TABLE IF NOT EXISTS books (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                path TEXT UNIQUE NOT NULL,
                title TEXT NOT NULL,
                author TEXT NOT NULL,
                cover_url TEXT,
                current_chapter INTEGER DEFAULT 1,
                updated_at REAL NOT NULL
            );
        """)
        conn.execute("""
            CREATE TABLE IF NOT EXISTS chapter_progress (
                book_id INTEGER NOT NULL,
                chapter_num INTEGER NOT NULL,
                position_sec REAL DEFAULT 0.0,
                duration_sec REAL DEFAULT 0.0,
                is_completed INTEGER DEFAULT 0,
                updated_at REAL NOT NULL,
                PRIMARY KEY (book_id, chapter_num),
                FOREIGN KEY (book_id) REFERENCES books(id) ON DELETE CASCADE
            );
        """)
        conn.execute("""
            CREATE TABLE IF NOT EXISTS chapter_titles (
                book_id INTEGER NOT NULL,
                chapter_num INTEGER NOT NULL,
                title TEXT NOT NULL,
                PRIMARY KEY (book_id, chapter_num)
            );
        """)
        conn.execute("""
            CREATE TABLE IF NOT EXISTS bookmarks (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                book_id INTEGER NOT NULL,
                chapter_num INTEGER NOT NULL,
                position_sec REAL NOT NULL,
                note TEXT,
                created_at REAL NOT NULL,
                FOREIGN KEY (book_id) REFERENCES books(id) ON DELETE CASCADE
            );
        """)
        conn.execute("""
            CREATE TABLE IF NOT EXISTS settings (
                key TEXT PRIMARY KEY,
                value TEXT NOT NULL
            );
        """)
        conn.commit()

def get_or_create_book(path: str, title: str, author: str, cover_url: str) -> int:
    with get_connection() as conn:
        row = conn.execute("SELECT id FROM books WHERE path = ?", (path,)).fetchone()
        now = time.time()
        if row:
            conn.execute("UPDATE books SET title = ?, author = ?, cover_url = ?, updated_at = ? WHERE id = ?",
                         (title, author, cover_url, now, row["id"]))
            conn.commit()
            return row["id"]
        else:
            cur = conn.execute("INSERT INTO books (path, title, author, cover_url, current_chapter, updated_at) VALUES (?, ?, ?, ?, ?, ?)",
                               (path, title, author, cover_url, 1, now))
            conn.commit()
            return cur.lastrowid

def get_book(book_id: int) -> Optional[Dict[str, Any]]:
    with get_connection() as conn:
        row = conn.execute("SELECT * FROM books WHERE id = ?", (book_id,)).fetchone()
        return dict(row) if row else None

def get_active_book() -> Optional[Dict[str, Any]]:
    with get_connection() as conn:
        row = conn.execute("SELECT * FROM books ORDER BY updated_at DESC LIMIT 1").fetchone()
        return dict(row) if row else None

def set_current_chapter(book_id: int, chapter_num: int):
    with get_connection() as conn:
        now = time.time()
        conn.execute("UPDATE books SET current_chapter = ?, updated_at = ? WHERE id = ?",
                     (chapter_num, now, book_id))
        conn.commit()

def save_chapter_progress(book_id: int, chapter_num: int, position_sec: float, duration_sec: float):
    with get_connection() as conn:
        now = time.time()
        is_completed = 1 if duration_sec > 0 and (position_sec >= duration_sec - 5.0) else 0
        conn.execute("""
            INSERT INTO chapter_progress (book_id, chapter_num, position_sec, duration_sec, is_completed, updated_at)
            VALUES (?, ?, ?, ?, ?, ?)
            ON CONFLICT(book_id, chapter_num) DO UPDATE SET
                position_sec = excluded.position_sec,
                duration_sec = CASE WHEN excluded.duration_sec > 0 THEN excluded.duration_sec ELSE chapter_progress.duration_sec END,
                is_completed = CASE WHEN excluded.is_completed = 1 THEN 1 ELSE chapter_progress.is_completed END,
                updated_at = excluded.updated_at
        """, (book_id, chapter_num, position_sec, duration_sec, is_completed, now))
        conn.commit()

def get_chapter_progress(book_id: int, chapter_num: int) -> Dict[str, Any]:
    with get_connection() as conn:
        row = conn.execute("SELECT * FROM chapter_progress WHERE book_id = ? AND chapter_num = ?",
                           (book_id, chapter_num)).fetchone()
        if row:
            return dict(row)
        return {"position_sec": 0.0, "duration_sec": 0.0, "is_completed": 0}

def get_all_progress(book_id: int) -> Dict[int, Dict[str, Any]]:
    with get_connection() as conn:
        rows = conn.execute("SELECT * FROM chapter_progress WHERE book_id = ?", (book_id,)).fetchall()
        return {r["chapter_num"]: dict(r) for r in rows}

def get_bookmarked_chapters(book_id: int) -> set:
    with get_connection() as conn:
        rows = conn.execute("SELECT DISTINCT chapter_num FROM bookmarks WHERE book_id = ?", (book_id,)).fetchall()
        return {r["chapter_num"] for r in rows}

def cache_titles(book_id: int, titles_dict: Dict[int, str]):
    with get_connection() as conn:
        items = [(book_id, k, v) for k, v in titles_dict.items()]
        conn.executemany("INSERT OR REPLACE INTO chapter_titles (book_id, chapter_num, title) VALUES (?, ?, ?)", items)
        conn.commit()

def get_all_titles(book_id: int) -> Dict[int, str]:
    with get_connection() as conn:
        rows = conn.execute("SELECT chapter_num, title FROM chapter_titles WHERE book_id = ?", (book_id,)).fetchall()
        return {r["chapter_num"]: r["title"] for r in rows}

def add_bookmark(book_id: int, chapter_num: int, position_sec: float, note: str = "") -> int:
    with get_connection() as conn:
        now = time.time()
        cur = conn.execute("INSERT INTO bookmarks (book_id, chapter_num, position_sec, note, created_at) VALUES (?, ?, ?, ?, ?)",
                           (book_id, chapter_num, position_sec, note, now))
        conn.commit()
        return cur.lastrowid

def get_bookmarks(book_id: int) -> List[Dict[str, Any]]:
    with get_connection() as conn:
        rows = conn.execute("SELECT * FROM bookmarks WHERE book_id = ? ORDER BY chapter_num ASC, position_sec ASC",
                            (book_id,)).fetchall()
        return [dict(r) for r in rows]

def set_setting(key: str, value: str):
    with get_connection() as conn:
        conn.execute("INSERT INTO settings (key, value) VALUES (?, ?) ON CONFLICT(key) DO UPDATE SET value = excluded.value",
                     (key, str(value)))
        conn.commit()

def get_setting(key: str, default: Optional[str] = None) -> Optional[str]:
    with get_connection() as conn:
        row = conn.execute("SELECT value FROM settings WHERE key = ?", (key,)).fetchone()
        return row["value"] if row else default
