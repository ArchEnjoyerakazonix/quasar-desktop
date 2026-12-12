"""
Tier 1 Feature Tests: Wallpaper Seed for the Generated Palette
==============================================================

The palette is derived from the wallpaper, so the whole feature rests on one
question: which file says what the wallpaper currently is.

Three files claimed to answer it -- quasar's own settings.json, the
QuickSwitcher state, and the wallpaper daemon's current.conf -- and the theme
engine read the first two. Both go stale: the daemon sets wallpapers per
monitor without telling either, and settings.json still pointed at a file that
had been deleted. Seeded with a dead path, ffmpeg found no frame, matugen
exited 1, and `triggerFallback()` replaced a perfectly good derived palette
with the built-in one, whose primary is #d0bcff -- the soft purple that looked
like a bad colour choice rather than a failure.

The daemon's current.conf is the authority: it is written by the thing that
actually puts the wallpaper on screen.
"""

import re
from pathlib import Path

import pytest

from tests.test_harness import get_project_root


DAEMON_CURRENT = "wallpaper-daemon/config/current.conf"


@pytest.fixture()
def appearance_src() -> str:
    return (get_project_root() / "services" / "AppearanceService.qml").read_text(encoding="utf-8")


def _strip_comments(text: str) -> str:
    text = re.sub(r"/\*.*?\*/", "", text, flags=re.DOTALL)
    return re.sub(r"//.*$", "", text, flags=re.MULTILINE)


class TestWallpaperSeedSource:
    """The seed comes from the file the wallpaper daemon actually writes."""

    def test_daemon_current_conf_is_watched(self, appearance_src: str):
        src = _strip_comments(appearance_src)
        assert DAEMON_CURRENT in src, (
            "AppearanceService must watch the wallpaper daemon's current.conf; "
            "without it the theme cannot follow a wallpaper the daemon set"
        )
        assert re.search(r"FileView\s*\{[^}]*wallpaper-daemon", src, re.DOTALL), \
            "current.conf must be read through a watched FileView, not once at startup"

    def test_daemon_path_outranks_the_stale_caches(self, appearance_src: str):
        """
        Last assignment wins in readState(), so the daemon's path must be
        applied after settings.json and the QuickSwitcher state.
        """
        src = _strip_comments(appearance_src)
        assigns = [m.start() for m in re.finditer(r"res\.wallpaperPath\s*=", src)]
        assert len(assigns) >= 3, f"expected three sources to assign the seed, found {len(assigns)}"
        # The daemon read and its assignment sit together; look at the statement
        # around the final write rather than only after it.
        window = src[max(0, assigns[-1] - 220): assigns[-1] + 80]
        assert "wallpaperDaemonFile" in window, (
            "the last writer of res.wallpaperPath must be the daemon's current.conf, got:\n" + window
        )
        reload = src.index("function reloadState")
        first_daemon = src.index("wallpaperDaemonFile", reload)
        assert first_daemon > assigns[0], "the daemon must be read after settings.json, not before"


class TestSeedFailureDoesNotRepaintTheDesktop:
    """A regeneration that fails must leave the working palette alone."""

    def test_fallback_does_not_clobber_a_derived_palette(self, appearance_src: str):
        src = _strip_comments(appearance_src)
        m = re.search(r"function triggerFallback\([^)]*\)[^{]*\{(.*?)\n    \}", src, re.DOTALL)
        assert m, "triggerFallback() not found"
        body = m.group(1)
        assert "paletteIsDerived" in body and "return" in body, (
            "triggerFallback() must refuse to overwrite a palette that was successfully "
            "derived; otherwise one unreadable wallpaper turns the whole desktop purple:\n" + body
        )
        guard = body.index("return")
        assert body.index("_applyPalette") > guard, "the guard must come before the palette is applied"

    def test_a_failure_names_the_seed_it_choked_on(self, appearance_src: str):
        """
        Existence is not checked up front on purpose: the seed is usually a
        video, and reading one through FileView to find out whether it is there
        would pull tens of megabytes into memory. ffmpeg already fails cheaply
        on a missing file -- what was missing is a warning that says which file,
        so the next person does not have to reconstruct it from three configs.
        """
        src = _strip_comments(appearance_src)
        warns = re.findall(r"console\.warn\((?:[^()]|\([^()]*\))*\)", src, re.DOTALL)
        for marker in ("frame", "matugen"):
            hits = [w for w in warns if marker in w.lower()]
            assert hits, f"no console.warn mentioning {marker!r}"
            for w in hits:
                assert "Seed" in w or "seed" in w or "wallpaperPath" in w, (
                    f"the {marker!r} warning must name the offending path, got:\n{w}"
                )
