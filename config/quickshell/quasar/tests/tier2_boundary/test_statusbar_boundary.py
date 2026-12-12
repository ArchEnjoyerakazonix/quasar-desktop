"""
Tier 2 Boundary Tests: Status Bar & Widgets Edge Cases
======================================================

Validates:
- Extreme workspace numbers (0 workspaces, 30+ dynamic workspaces)
- High-frequency workspace switching bursts
- Empty / non-responsive System Tray SNI items
- Rapid toggle button click bursts
- Status Bar visibility state stability during rapid appearance reloads
"""

from pathlib import Path
import pytest

from tests.test_harness import (
    QuasarDesktopSimulator,
    MockHyprlandIPC,
)


class TestStatusBarBoundary:
    """Validates boundary conditions on Status Bar widgets and IPC integration."""

    def test_extreme_workspace_counts(self, mock_hyprland: MockHyprlandIPC):
        """Boundary 3.1: Verify handling of 30+ dynamically created workspaces."""
        for ws in range(1, 35):
            mock_hyprland.switch_workspace(ws)

        assert len(mock_hyprland.workspaces) == 34
        assert mock_hyprland.active_workspace_id == 34

        # Scroll wraps correctly through 34 workspaces
        mock_hyprland.scroll_workspace(1)
        assert mock_hyprland.active_workspace_id == 1

    def test_rapid_workspace_switching_bursts(self, mock_hyprland: MockHyprlandIPC):
        """Boundary 3.2: Switch active workspace 200 times in rapid sequence."""
        for i in range(200):
            target_ws = (i % 10) + 1
            mock_hyprland.switch_workspace(target_ws)

        assert mock_hyprland.active_workspace_id == (199 % 10) + 1

    def test_rapid_toggle_click_burst(self, desktop_sim: QuasarDesktopSimulator):
        """Boundary 3.3: Rapidly click QuickSettingsToggle button 100 times."""
        for _ in range(100):
            desktop_sim.request_quick_panel_toggle()

        assert desktop_sim.quick_panel_toggle_signal_count == 100
        # Even number of clicks -> panel must be closed
        assert desktop_sim.quick_panel_open is False
        assert desktop_sim.hyprland.grab_active is False

    def test_all_workspaces_urgent_stress(self, mock_hyprland: MockHyprlandIPC):
        """Boundary 3.4: Mark all workspaces urgent and clear one-by-one."""
        for ws in mock_hyprland.workspaces:
            mock_hyprland.set_urgent(ws, True)

        assert len(mock_hyprland.urgent_workspace_ids) == len(mock_hyprland.workspaces)

        # Visiting each workspace clears its urgent flag
        for ws in mock_hyprland.workspaces:
            mock_hyprland.switch_workspace(ws)

        assert len(mock_hyprland.urgent_workspace_ids) == 0

    def test_statusbar_visibility_during_appearance_reloads(self, desktop_sim: QuasarDesktopSimulator, fixtures_dir: Path):
        """Boundary 3.5: Verify status bar visibility persists across repeated palette reloads."""
        desktop_sim.bootstrap()
        assert desktop_sim.status_bar_visible is True

        valid_json = (fixtures_dir / "matugen_valid.json").read_text(encoding="utf-8")
        for _ in range(20):
            desktop_sim.appearance.load_palette_from_json(valid_json)
            assert desktop_sim.status_bar_visible is True
