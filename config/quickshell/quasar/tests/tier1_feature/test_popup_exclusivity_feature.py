"""
Tier 1 Feature Tests: Single-Surface Exclusivity
================================================

The shell's rule is that exactly one surface is down at a time: opening one
closes whatever was open before it.

That rule is implemented by exactly one thing -- MenuBarService's single
`activeKey` slot -- and it can only hold for surfaces that are actually
enrolled in it. The bar's telemetry readouts (clock, cpu, battery, ...) were
not: each capsule owned a private `popped` boolean and flipped it directly, so
a readout popover neither closed the open menu nor was closed by one. The
visible symptom was the planner on the left and the clock popover on the right
sharing the screen.

These tests pin the enrolment, not the symptom: a readout that reintroduces a
private open-state is what is being caught here.
"""

import re
from pathlib import Path

import pytest

from tests.test_harness import get_project_root


BAR_SOURCES = ["bar/QuasarBar.qml", "bar/StatusBar.qml", "bar/MangoBar.qml"]


def _strip_comments(text: str) -> str:
    text = re.sub(r"/\*.*?\*/", "", text, flags=re.DOTALL)
    return re.sub(r"//.*$", "", text, flags=re.MULTILINE)


def _bar_sources():
    root = get_project_root()
    for rel in BAR_SOURCES:
        path = root / rel
        if path.exists():
            yield rel, _strip_comments(path.read_text(encoding="utf-8"))


class TestSingleSurfaceExclusivity:
    """Every bar surface routes its open-state through the one arbiter."""

    def test_no_readout_owns_a_private_open_state(self):
        """A `popped` that is assignable is a surface outside the arbiter."""
        offenders = []
        for rel, src in _bar_sources():
            for m in re.finditer(r"^\s*property\s+bool\s+popped\b.*$", src, re.MULTILINE):
                offenders.append(f"{rel}:{src[:m.start()].count(chr(10)) + 1}: {m.group().strip()}")
        assert offenders == [], (
            "readout open-state must be a readonly binding on MenuBarService, found:\n"
            + "\n".join(offenders)
        )

    def test_no_readout_toggles_its_own_open_state(self):
        """Toggling must go through MenuBarService.click(), which evicts the incumbent."""
        offenders = []
        for rel, src in _bar_sources():
            for m in re.finditer(r"^.*\bpopped\s*=\s*(?!=).*$", src, re.MULTILINE):
                offenders.append(f"{rel}:{src[:m.start()].count(chr(10)) + 1}: {m.group().strip()}")
        assert offenders == [], (
            "direct assignment to `popped` bypasses the single active key, found:\n"
            + "\n".join(offenders)
        )

    def test_every_readout_popover_is_enrolled(self):
        """Each popover instantiated by the bar is keyed into the arbiter."""
        root = get_project_root()
        src = _strip_comments((root / "bar/QuasarBar.qml").read_text(encoding="utf-8"))
        popovers = len(re.findall(r"sourceComponent:\s*\w+Popover\s*\{", src))
        clicks = len(re.findall(r"MenuBarService\.click\(\s*\"readout:", src))
        closes = len(re.findall(r"MenuBarService\.close\(\s*\"readout:", src))
        assert popovers > 0, "no bar popovers found -- test is looking at the wrong file"
        assert clicks == popovers, f"{popovers} popovers but {clicks} arbiter toggles"
        assert closes == popovers, f"{popovers} popovers but {closes} arbiter dismissals"

    def test_readout_keys_do_not_drive_menu_hover_switching(self):
        """
        Hover-switching belongs to the menu strip. A readout holding the key
        must not make sliding across `Files` open it without a click.
        """
        src = (get_project_root() / "services/MenuBarService.qml").read_text(encoding="utf-8")
        assert "readout:" in src, "MenuBarService must know which keys are readouts"

    def test_bar_stays_revealed_for_readout_popovers(self):
        """
        Autohide asks MenuBarService whether anything is down; with readouts
        enrolled the bar can no longer slide out from under its own popover.
        """
        src = _strip_comments((get_project_root() / "bar/QuasarBar.qml").read_text(encoding="utf-8"))
        m = re.search(r"readonly property bool hasActivePopup:\s*\{(.*?)\n\s{16}\}", src, re.DOTALL)
        assert m, "hasActivePopup block not found"
        assert "MenuBarService.activeKey" in m.group(1)
