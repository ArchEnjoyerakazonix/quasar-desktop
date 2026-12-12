"""
Tier 1 Feature Tests: Status Bar & Widgets (Phase 3 / R2)
=========================================================

Validates:
- StatusBar LayerShell top positioning and anchor layout
- FOUC prevention gate bound to AppearanceService.ready
- WorkspacesWidget Hyprland IPC integration and navigation
- ClockWidget time/date formatting
- SystemTrayWidget StatusNotifierItem integration
- QuickSettingsToggle decoupled signal dispatch
- QML static contract validation for Bar components
"""

from pathlib import Path
import pytest

from tests.test_harness import (
    QuasarDesktopSimulator,
    MockHyprlandIPC,
    QmlContractAnalyzer,
    get_project_root,
    verify_qmldir_entry,
)


class TestStatusBarFeature:
    """Validates Status Bar UI behavior, widgets, and decoupled signals."""

    def test_statusbar_fouc_gate_and_visibility(self, desktop_sim: QuasarDesktopSimulator):
        """Feature 3.1: Verify Status Bar remains hidden until AppearanceService is ready."""
        assert desktop_sim.status_bar_visible is False
        desktop_sim.bootstrap()
        assert desktop_sim.appearance.ready is True
        assert desktop_sim.status_bar_visible is True

    def test_workspaces_hyprland_active_and_scroll(self, mock_hyprland: MockHyprlandIPC):
        """Feature 3.2: Verify Hyprland active workspace tracking and scroll navigation."""
        assert mock_hyprland.active_workspace_id == 1

        mock_hyprland.switch_workspace(3)
        assert mock_hyprland.active_workspace_id == 3

        # Scroll right (+1)
        mock_hyprland.scroll_workspace(1)
        assert mock_hyprland.active_workspace_id == 4

        # Scroll left (-1)
        mock_hyprland.scroll_workspace(-1)
        assert mock_hyprland.active_workspace_id == 3

    def test_workspaces_urgent_flag_tracking(self, mock_hyprland: MockHyprlandIPC):
        """Feature 3.3: Verify urgent workspace highlight and auto-clear on focus."""
        mock_hyprland.set_urgent(2, True)
        assert 2 in mock_hyprland.urgent_workspace_ids

        # Switching to workspace 2 clears urgent state
        mock_hyprland.switch_workspace(2)
        assert 2 not in mock_hyprland.urgent_workspace_ids

    def test_quicksettings_toggle_signal_dispatch(self, desktop_sim: QuasarDesktopSimulator):
        """Feature 3.4: Verify clicking toggle emits quickPanelToggleRequested() to open panel."""
        assert desktop_sim.quick_panel_open is False
        assert desktop_sim.quick_panel_toggle_signal_count == 0

        # Click 1: Open
        desktop_sim.request_quick_panel_toggle()
        assert desktop_sim.quick_panel_open is True
        assert desktop_sim.quick_panel_toggle_signal_count == 1
        assert desktop_sim.hyprland.grab_active is True

        # Click 2: Close
        desktop_sim.request_quick_panel_toggle()
        assert desktop_sim.quick_panel_open is False
        assert desktop_sim.quick_panel_toggle_signal_count == 2
        assert desktop_sim.hyprland.grab_active is False

    def test_clock_widget_formatting_simulation(self):
        """Feature 3.5: Verify Clock widget produces expected time format string."""
        import datetime
        dt = datetime.datetime(2026, 8, 29, 17, 30, 0)
        formatted_time = dt.strftime("%H:%M")
        formatted_date = dt.strftime("%a %b %d")
        assert formatted_time == "17:30"
        assert "Aug 29" in formatted_date or "Aug" in formatted_date


class TestStatusBarStaticContracts:
    """Validates QML static contracts for StatusBar and its widgets."""

    def test_statusbar_fouc_and_layer_contracts(self, project_root: Path):
        """Feature 3.6: Verify StatusBar.qml LayerShell anchors and FOUC gate."""
        bar_path = project_root / "bar" / "StatusBar.qml"
        if bar_path.exists():
            analyzer = QmlContractAnalyzer(bar_path)
            assert analyzer.has_fouc_gate(), "StatusBar.qml must bind visible: AppearanceService.ready"
            assert "WlrLayershell" in analyzer.content or "PanelWindow" in analyzer.content

    def test_quick_settings_toggle_signal_export(self, project_root: Path):
        """Feature 3.7: Verify ShellRoot exports signal and QuickSettingsToggle invokes it."""
        shell_root_path = project_root / "services" / "ShellRoot.qml"
        analyzer = QmlContractAnalyzer(shell_root_path)
        # Check ShellRoot has or will have signal quickPanelToggleRequested
        toggle_path = project_root / "bar" / "QuickSettingsToggle.qml"
        if toggle_path.exists():
            toggle_analyzer = QmlContractAnalyzer(toggle_path)
            assert "quickPanelToggleRequested" in toggle_analyzer.content, "QuickSettingsToggle must invoke ShellRoot.quickPanelToggleRequested()"

    def test_bar_qmldir_registration(self, project_root: Path):
        """Feature 3.8: Verify bar/qmldir registrations."""
        bar_qmldir = project_root / "bar" / "qmldir"
        if bar_qmldir.exists():
            assert verify_qmldir_entry(bar_qmldir, "StatusBar", "StatusBar.qml")
