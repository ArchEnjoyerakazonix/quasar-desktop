import re
import zipfile
from pathlib import Path
from typing import Dict, List, Optional, Tuple
from config import DEFAULT_AUDIOBOOK_DIR, DEFAULT_EPUB_PATH, DEFAULT_ARTIST, DEFAULT_ALBUM

class AudiobookLibrary:
    def __init__(self, audio_dir: Path = DEFAULT_AUDIOBOOK_DIR, epub_path: Path = DEFAULT_EPUB_PATH):
        self.audio_dir = Path(audio_dir)
        self.epub_path = Path(epub_path)
        self.chapter_titles: Dict[int, str] = {}
        self.load_epub_titles()

    def load_epub_titles(self):
        """Extract chapter titles from SQLite cache or EPUB TOC file (book.ncx)."""
        import db
        cached = db.get_all_titles(1)
        if cached:
            self.chapter_titles = cached
            return

        if not self.epub_path.exists():
            return
        try:
            with zipfile.ZipFile(self.epub_path) as z:
                toc_files = [f for f in z.namelist() if "toc" in f.lower() or f.endswith(".ncx")]
                if not toc_files:
                    return
                content = z.read(toc_files[0]).decode("utf-8", errors="ignore")
                matches = re.findall(r'<text>(Глава\s+(\d+)[^<]*)</text>', content)
                for full_title, num_str in matches:
                    num = int(num_str)
                    clean_title = re.sub(r'\s+', ' ', full_title).strip()
                    self.chapter_titles[num] = clean_title
            if self.chapter_titles:
                db.cache_titles(1, self.chapter_titles)
        except Exception as e:
            print(f"[library] error parsing epub titles: {e}")

    def get_chapter_title(self, chapter_num: int) -> str:
        if chapter_num in self.chapter_titles:
            return self.chapter_titles[chapter_num]
        return f"Глава {chapter_num}"

    def get_chapter_file(self, chapter_num: int) -> Optional[Path]:
        """Find the mp3 file for a given chapter number."""
        # Common patterns: Chapter_541.mp3, Chapter_01.mp3, Chapter_1.mp3
        candidates = [
            self.audio_dir / f"Chapter_{chapter_num}.mp3",
            self.audio_dir / f"Chapter_{chapter_num:02d}.mp3",
            self.audio_dir / f"Chapter_{chapter_num:03d}.mp3",
            self.audio_dir / f"chapter_{chapter_num}.mp3",
        ]
        for c in candidates:
            if c.exists() and not c.name.endswith(".tmp"):
                return c
        return None

    def list_available_chapters(self) -> List[int]:
        """List all completed synthesized chapters sorted numerically."""
        if not self.audio_dir.exists():
            return []
        chapters = []
        pattern = re.compile(r'^[Cc]hapter_(\d+)\.mp3$')
        for f in self.audio_dir.iterdir():
            if f.is_file():
                m = pattern.match(f.name)
                if m:
                    chapters.append(int(m.group(1)))
        return sorted(set(chapters))

    def get_cover_path(self) -> Optional[Path]:
        for name in ["cover.jpg", "cover.png", "cover_art.png", "cover.jpeg"]:
            p = self.audio_dir / name
            if p.exists():
                return p
        return None

    def get_cover_url(self) -> str:
        p = self.get_cover_path()
        if p:
            return f"file://{p.resolve()}"
        return ""
