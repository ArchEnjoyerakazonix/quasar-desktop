"""
Tier 1 Feature Tests: Palette Propagation to Non-Live Clients
=============================================================

fastfetch reads its colours from a config file at start, so the shell rewrites
that file whenever the palette moves -- from ~/.config/quasar/theme.json, which
the shell has just written itself.

Two things made it show a colour nobody chose:

  * The writer and the reader were launched as two independent processes in the
    same breath. theme-sync.py read theme.json 2 ms before Quickshell's write
    landed, so fastfetch was always one palette behind.

  * At start, before any settings file has been read, the wallpaper is unknown.
    With accentSource set to "wallpaper" the code still fell through to the
    default accent (#7CD9A2, mint green) and published a palette derived from
    it. That transient is what fastfetch caught and kept.
"""

import re
from pathlib import Path

import pytest

from tests.test_harness import get_project_root


def _strip_comments(text: str) -> str:
    text = re.sub(r"/\*.*?\*/", "", text, flags=re.DOTALL)
    return re.sub(r"//.*$", "", text, flags=re.MULTILINE)


@pytest.fixture()
def quasar_src() -> str:
    return _strip_comments((get_project_root() / "services" / "QuasarService.qml").read_text(encoding="utf-8"))


@pytest.fixture()
def appearance_src() -> str:
    return _strip_comments((get_project_root() / "services" / "AppearanceService.qml").read_text(encoding="utf-8"))


class TestFastfetchReadsTheThemeThatWasJustWritten:

    def test_sync_is_not_fired_alongside_the_write(self, quasar_src: str):
        """Both in one handler is a race: the reader can win."""
        m = re.search(r"function onPaletteChanged\(\)\s*\{(.*?)\n        \}", quasar_src, re.DOTALL)
        assert m, "onPaletteChanged handler not found"
        body = m.group(1)
        assert not ("syncTheme()" in body and "syncFastfetch()" in body), (
            "syncFastfetch() must not be launched in the same breath as syncTheme(); "
            "it reads the file syncTheme() is still writing:\n" + body
        )

    def test_sync_is_chained_to_the_write_finishing(self, quasar_src: str):
        """The reader runs from the writer's exit, so the bytes are on disk."""
        assert re.search(r"id:\s*syncProcess(.|\n)*?onExited", quasar_src), \
            "the theme writer must have an onExited handler to chain from"
        m = re.search(r"id:\s*syncProcess(?:.|\n)*?onExited[^}]*\{((?:.|\n)*?)\n        \}", quasar_src)
        assert m and "syncFastfetch" in m.group(1), \
            "syncFastfetch() must be called when the theme write has finished"


class TestNoPaletteIsPublishedBeforeTheWallpaperIsKnown:

    def test_wallpaper_mode_does_not_fall_back_to_the_default_accent(self, appearance_src: str):
        """
        Waiting is correct here. Deriving from the default accent produces a
        complete, plausible palette that every downstream client then adopts.
        """
        m = re.search(r"function reseedPalette\(\):\s*void\s*\{((?:.|\n)*?)\n    \}", appearance_src)
        assert m, "reseedPalette() not found"
        body = m.group(1)
        idx = body.find("wantsWallpaper")
        assert idx != -1, "wantsWallpaper not computed"
        assert re.search(r'accentSource\s*===\s*"wallpaper"[^\n]*\n[^\n]*return', body) or \
               re.search(r'if\s*\([^)]*accentSource\s*===\s*"wallpaper"[^)]*desktopWallpaper\s*===\s*""[^)]*\)\s*\n?\s*return', body), (
            "reseedPalette() must return early while the wallpaper is still unknown "
            "instead of seeding from the default accent:\n" + body
        )
