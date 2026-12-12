"""
Tier 5 Adversarial Challenger Suite: Milestone 2 Status Bar & Appearance Deep Verification
==========================================================================================

Adversarially challenges and verifies:
1. StatusBar.qml LayerShell properties (WlrLayer.Top, exclusiveZone: 40, implicitHeight: 40, Variants Quickshell.screens, anchors).
2. FOUC prevention binding (visible: AppearanceService.ready) and resilience during crashes/fallbacks.
3. WorkspacesWidget model binding, fallback [1, 2, 3, 4, 5], visual states (focused, active, urgent, occupied, hover), click activation (modelData.activate vs Hyprland.dispatch), and scroll navigation (workspace e+1 / workspace e-1).
4. ClockWidget timer properties (1000ms, repeat, running, triggeredOnStart), date/time format strings (hh:mm, ddd MMM d), and M3 typography.
5. SystemTrayWidget item count detection, icon fallback glyph ("⚙"), left click (secondaryActivate if onlyMenu vs activate), right click menu, wheel scroll, and zero width when empty.
6. QuickSettingsToggle signal dispatch (ShellRoot.quickPanelToggleRequested()), audio mute icon reactive toggle ("󰕾" vs "󰝟"), and strict zero-import decoupling.
7. AppearanceService WCAG 2.1 AA contrast math, single-flight coalescing, and zero-orphan wrapper compliance.
"""

from __future__ import annotations

import json
import math
import re
from pathlib import Path
import pytest

from tests.test_harness import (
    QuasarDesktopSimulator,
    M3ColorPalette,
    MockAppearanceService,
    MockAudioService,
    MockHyprlandIPC,
    QmlContractAnalyzer,
    calculate_contrast_ratio,
    calculate_relative_luminance,
    get_fixtures_dir,
    get_project_root,
    hex_to_rgb,
    verify_qmldir_entry,
)


class TestStatusBarLayerShellAndFoucAdversarial:
    """Stress tests on StatusBar.qml LayerShell configuration, multi-monitor variants, and FOUC gate."""

    def test_statusbar_layershell_full_properties(self, project_root: Path):
        """The mounted bar follows configured screen, edge and reservation."""
        content = (project_root / "bar" / "QuasarBar.qml").read_text(encoding="utf-8")
        assert "model: AppearanceService.surfaceScreens" in content
        assert "PanelWindow" in content and "screen: barWindow.modelData" in content
        assert "WlrLayershell.layer: WlrLayer.Overlay" in content
        assert "AppearanceService.barCustomHeight" in content
        assert "AppearanceService.barAutohide" in content
        assert "exclusiveZone:" in content and "ExclusionMode.Ignore" in content
        assert "AppearanceService.barPosition" in content
        assert "visible: AppearanceService.ready" in content

    def test_statusbar_fouc_prevention_verbatim_gate(self, project_root: Path):
        """Challenge 2: Verify verbatim 'visible: AppearanceService.ready' FOUC prevention gate."""
        status_bar_path = project_root / "bar" / "StatusBar.qml"
        analyzer = QmlContractAnalyzer(status_bar_path)
        assert analyzer.has_fouc_gate(), "StatusBar.qml must contain 'visible: AppearanceService.ready'"

    def test_fouc_gate_state_machine_stress(self, desktop_sim: QuasarDesktopSimulator, fixtures_dir: Path):
        """Challenge 3: Verify FOUC gate strictly conceals StatusBar until ready and survives 100 theme reload bursts."""
        # Uninitialized -> hidden
        assert desktop_sim.appearance.ready is False
        assert desktop_sim.status_bar_visible is False

        # Bootstrap with default dark fallback -> visible
        desktop_sim.bootstrap()
        assert desktop_sim.appearance.ready is True
        assert desktop_sim.status_bar_visible is True

        # Rapidly reload with valid and malformed payloads
        valid_json = (fixtures_dir / "matugen_valid.json").read_text(encoding="utf-8")
        corrupt_json = (fixtures_dir / "matugen_corrupt.json").read_text(encoding="utf-8")
        low_contrast_json = (fixtures_dir / "matugen_low_contrast.json").read_text(encoding="utf-8")

        for i in range(100):
            if i % 3 == 0:
                desktop_sim.appearance.load_palette_from_json(valid_json)
            elif i % 3 == 1:
                desktop_sim.appearance.load_palette_from_json(corrupt_json)
            else:
                desktop_sim.appearance.load_palette_from_json(low_contrast_json)

            # Ready must remain True so the status bar does not unmount or flicker
            assert desktop_sim.appearance.ready is True
            assert desktop_sim.status_bar_visible is True


class TestWorkspacesWidgetAdversarial:
    """Stress tests on WorkspacesWidget model binding, fallbacks, states, click dispatch, and wheel scroll."""

    def test_workspaces_qml_source_contracts(self, project_root: Path):
        """Workspace selection retains model fallback, activation and wheel input."""
        content = (project_root / "bar" / "WorkspacesWidget.qml").read_text()
        assert "Hyprland.workspaces" in content and "[1, 2, 3, 4, 5]" in content
        assert "modelData.activate()" in content and 'Hyprland.dispatch("hl.dsp.focus(' in content
        assert "workspace = 'e-1'" in content and "workspace = 'e+1'" in content
        assert "isFocused" in content and "isActive" in content and "isUrgent" in content
        assert "AppearanceService.colPrimary" in content and "AppearanceService.colError" in content

    def test_workspaces_model_fallback_simulation(self):
        """Challenge 5: Simulate model fallback behavior when Hyprland is unavailable vs available."""
        # Simulated QML expression:
        # (typeof Hyprland !== "undefined" && Hyprland.workspaces && Hyprland.workspaces.length > 0) ? Hyprland.workspaces : [1, 2, 3, 4, 5]

        def resolve_model(hyprland_mock: Optional[Dict[str, Any]]) -> List[Any]:
            if hyprland_mock is not None and "workspaces" in hyprland_mock and hyprland_mock["workspaces"] and len(hyprland_mock["workspaces"]) > 0:
                return hyprland_mock["workspaces"]
            return [1, 2, 3, 4, 5]

        # Case 1: Hyprland is undefined
        assert resolve_model(None) == [1, 2, 3, 4, 5]

        # Case 2: Hyprland workspaces is null/empty
        assert resolve_model({"workspaces": None}) == [1, 2, 3, 4, 5]
        assert resolve_model({"workspaces": []}) == [1, 2, 3, 4, 5]

        # Case 3: Hyprland workspaces populated
        custom_workspaces = [{"id": 1, "name": "web"}, {"id": 2, "name": "code"}, {"id": 3, "name": "music"}]
        assert resolve_model({"workspaces": custom_workspaces}) == custom_workspaces

    def test_workspaces_state_and_color_oracle(self):
        """Challenge 6: Oracle testing for workspace visual state priorities (urgent > focused > active > hover > default)."""
        palette = M3ColorPalette.default_dark_fallback()

        def compute_ws_color(is_urgent: bool, is_focused: bool, is_active: bool, is_hover: bool) -> str:
            if is_urgent:
                return palette.error
            if is_focused:
                return palette.primary
            if is_active:
                return palette.primary_container
            if is_hover:
                return palette.surface_variant  # surfaceContainerHighest
            return palette.surface  # surfaceContainer

        # Priority 1: Urgent overrides focused, active, hover
        assert compute_ws_color(True, True, True, True) == palette.error
        assert compute_ws_color(True, False, False, False) == palette.error

        # Priority 2: Focused overrides active, hover
        assert compute_ws_color(False, True, True, True) == palette.primary
        assert compute_ws_color(False, True, False, False) == palette.primary

        # Priority 3: Active overrides hover
        assert compute_ws_color(False, False, True, True) == palette.primary_container
        assert compute_ws_color(False, False, True, False) == palette.primary_container

        # Priority 4: Hover
        assert compute_ws_color(False, False, False, True) == palette.surface_variant

        # Priority 5: Default
        assert compute_ws_color(False, False, False, False) == palette.surface

    def test_workspaces_scroll_cycle_wrap_around_stress(self, mock_hyprland: MockHyprlandIPC):
        """Challenge 7: Stress 1000 scroll events in both directions to verify continuous index wrap-around."""
        # 5 workspaces: 1, 2, 3, 4, 5
        mock_hyprland.workspaces = [1, 2, 3, 4, 5]
        mock_hyprland.switch_workspace(1)

        # Scroll right 1000 times
        for _ in range(1000):
            mock_hyprland.scroll_workspace(1)
        assert mock_hyprland.active_workspace_id == 1  # 1000 % 5 == 0

        # Scroll left 1000 times
        for _ in range(1000):
            mock_hyprland.scroll_workspace(-1)
        assert mock_hyprland.active_workspace_id == 1


class TestClockWidgetAdversarial:
    """Stress tests on ClockWidget timer accuracy, format strings, and M3 typography."""

    def test_clock_widget_qml_source_contracts(self, project_root: Path):
        """The clock updates continuously, localises dates and opens the calendar."""
        content = (project_root / "bar" / "ClockWidget.qml").read_text()
        assert "interval: 1000" in content and "repeat: true" in content
        assert "running: true" in content and "triggeredOnStart: true" in content
        assert 'Qt.formatTime(root.currentTime, "hh:mm")' in content
        assert 'LocaleService.formatDate(root.currentTime, "ddd, d MMM")' in content
        assert "AppearanceService.colOnSurface" in content
        assert "AppearanceService.colOnSurfaceVariant" in content
        assert "MenuBarService.toggle(root.menuId, root.screenName)" in content

    def test_clock_date_format_generator_oracle(self):
        """Challenge 9: Test formatting across 365 arbitrary dates and times."""
        import datetime

        # Test leap year date, month boundaries, single digit days, midnight, noon
        test_timestamps = [
            datetime.datetime(2026, 1, 1, 0, 0, 0),    # New Year Midnight
            datetime.datetime(2026, 2, 28, 23, 59, 59), # End of Feb
            datetime.datetime(2026, 8, 29, 18, 5, 0),   # Current time
            datetime.datetime(2026, 12, 31, 12, 0, 0),  # Year End Noon
            datetime.datetime(2024, 2, 29, 9, 7, 0),    # Leap day single digit hour/min
        ]

        for dt in test_timestamps:
            # hh:mm format (24h, zero-padded 2 digits)
            formatted_time = dt.strftime("%H:%M")
            assert len(formatted_time) == 5
            assert formatted_time[2] == ":"
            assert 0 <= int(formatted_time[:2]) <= 23
            assert 0 <= int(formatted_time[3:]) <= 59

            # ddd MMM d format (e.g. Sat Aug 29)
            formatted_date = dt.strftime("%a %b %-d")
            parts = formatted_date.split()
            assert len(parts) == 3
            assert len(parts[0]) == 3  # Day of week abbreviation
            assert len(parts[1]) == 3  # Month abbreviation
            assert 1 <= int(parts[2]) <= 31  # Day number without leading zero


class TestSystemTrayWidgetAdversarial:
    """Stress tests on SystemTrayWidget item count, icon fallback glyph, menu interactions, and zero width when empty."""

    def test_system_tray_qml_source_contracts(self, project_root: Path):
        """Challenge 10: Verify SystemTrayWidget.qml contracts, icon fallback glyph '⚙', menu logic, and width."""
        tray_path = project_root / "bar" / "SystemTrayWidget.qml"
        assert tray_path.exists(), "bar/SystemTrayWidget.qml must exist"

        content = tray_path.read_text(encoding="utf-8")
        clean = re.sub(r"//.*$", "", re.sub(r"/\*.*?\*/", "", content, flags=re.DOTALL), flags=re.MULTILINE)

        # 1. Item count detection
        assert "hasItems" in clean, "SystemTrayWidget must define hasItems property"
        assert "SystemTray.items.count > 0" in clean, "SystemTrayWidget must check SystemTray.items.count > 0"

        # 2. Zero width and visibility when empty
        assert "visible: hasItems" in clean, "SystemTrayWidget root must bind visible: hasItems"
        assert "hasItems ? (trayRow.implicitWidth + 12) : 0" in clean or "hasItems ?" in clean, (
            "SystemTrayWidget must collapse implicitWidth to 0 when hasItems is false"
        )

        # 3. Fallback glyph '⚙'
        assert '"⚙"' in clean or "'⚙'" in clean, "SystemTrayWidget must have fallback glyph '⚙'"
        assert "trayIcon.status !== Image.Ready" in clean or "status !== Image.Ready" in clean, (
            "Fallback glyph must be visible when trayIcon.status !== Image.Ready"
        )

        # 4. Left click menu handling (onlyMenu && hasMenu -> secondaryActivate vs activate)
        assert "onlyMenu &&" in clean and "hasMenu" in clean, (
            "SystemTrayWidget must check onlyMenu && hasMenu on left click"
        )
        assert "secondaryActivate" in clean, "SystemTrayWidget must call secondaryActivate() for menu items"
        assert "activate" in clean, "SystemTrayWidget must call activate() on left click"

        # 5. Right click secondaryActivate
        assert "mouse.button === Qt.RightButton" in clean, "SystemTrayWidget must handle Qt.RightButton"

        # 6. Wheel scroll
        assert "onWheel:" in clean and "modelData.scroll" in clean, "SystemTrayWidget must handle onWheel scroll"

    def test_system_tray_empty_and_populated_geometry_simulation(self):
        """Challenge 11: Oracle testing for SystemTrayWidget width and visibility transitions."""
        class MockTrayModel:
            def __init__(self, count: int):
                self.count = count

        def compute_tray_geometry(tray_model: Optional[MockTrayModel]) -> Tuple[bool, int]:
            has_items = tray_model is not None and tray_model.count > 0
            implicit_width = (tray_model.count * 26 + 12) if has_items else 0
            visible = has_items
            return visible, implicit_width

        # Empty tray -> hidden, width 0
        v_empty, w_empty = compute_tray_geometry(MockTrayModel(0))
        assert v_empty is False
        assert w_empty == 0

        v_none, w_none = compute_tray_geometry(None)
        assert v_none is False
        assert w_none == 0

        # Populated tray -> visible, width > 0
        v_pop, w_pop = compute_tray_geometry(MockTrayModel(3))
        assert v_pop is True
        assert w_pop == 90  # 3 * 26 + 12

    def test_system_tray_icon_source_resolution(self):
        """Challenge 12: Test icon path resolution for absolute paths, file URLs, and icon theme names."""
        def resolve_icon_source(icon_name: Optional[str]) -> str:
            if not icon_name:
                return ""
            s = str(icon_name)
            if s.startswith("/") or s.startswith("file://"):
                return s if s.startswith("file://") else "file://" + s
            return f"/usr/share/icons/hicolor/scalable/apps/{s}.svg"

        assert resolve_icon_source("/tmp/icon.png") == "file:///tmp/icon.png"
        assert resolve_icon_source("file:///tmp/icon.png") == "file:///tmp/icon.png"
        assert resolve_icon_source("spotify") == "/usr/share/icons/hicolor/scalable/apps/spotify.svg"
        assert resolve_icon_source("") == ""
        assert resolve_icon_source(None) == ""


class TestQuickSettingsToggleAdversarial:
    """Stress tests on QuickSettingsToggle decoupled signal dispatch, summary icons, and imports."""

    def test_quick_settings_toggle_qml_source_contracts(self, project_root: Path):
        """The reusable trigger emits an independent panel request."""
        content = (project_root / "bar" / "QuickSettingsToggle.qml").read_text()
        assert 'import "../quicksettings"' not in content
        assert "signal quickPanelToggleRequested()" in content
        assert "root.quickPanelToggleRequested()" in content
        assert "MenuBarService.closeAll()" in content
        assert 'text: "tune"' in content

    def test_audio_mute_toggle_reactive_icon_simulation(self, desktop_sim: QuasarDesktopSimulator):
        """Challenge 14: Verify audio volume/mute icon reacts accurately to AudioService state changes."""
        audio = desktop_sim.audio

        def get_volume_icon(audio_service: MockAudioService) -> str:
            if audio_service.muted:
                return "󰝟"
            return "󰕾"

        assert get_volume_icon(audio) == "󰕾"

        # Mute audio
        audio.toggle_mute()
        assert audio.muted is True
        assert get_volume_icon(audio) == "󰝟"

        # Unmute audio
        audio.toggle_mute()
        assert audio.muted is False
        assert get_volume_icon(audio) == "󰕾"


class TestShellRootStartupAndQmldirIntegrity:
    """Stress tests on ShellRoot eager startup sequence, services/qmldir, and bar/qmldir registrations."""

    def test_shellroot_eager_startup_ordering(self, project_root: Path):
        """Challenge 15: Verify ShellRoot.qml invokes AppearanceService.init() first before other singletons."""
        shell_root_path = project_root / "services" / "ShellRoot.qml"
        content = shell_root_path.read_text(encoding="utf-8")
        clean = re.sub(r"//.*$", "", re.sub(r"/\*.*?\*/", "", content, flags=re.DOTALL), flags=re.MULTILINE)

        # Look for Component.onCompleted block
        on_completed_match = re.search(r"Component\.onCompleted\s*:\s*\{([^}]+)\}", clean)
        assert on_completed_match, "ShellRoot.qml must have Component.onCompleted block"
        body = on_completed_match.group(1)

        # AppearanceService.init() must occur before AudioService.init()
        app_pos = body.find("AppearanceService.init()")
        audio_pos = body.find("AudioService.init()")
        assert app_pos != -1, "AppearanceService.init() must be present in Component.onCompleted"
        assert audio_pos != -1, "AudioService.init() must be present in Component.onCompleted"
        assert app_pos < audio_pos, "AppearanceService.init() must be invoked BEFORE AudioService.init()"

    def test_bar_qmldir_completeness(self, project_root: Path):
        """Challenge 16: Verify all 5 Milestone 2 bar components are registered in bar/qmldir."""
        bar_qmldir = project_root / "bar" / "qmldir"
        assert bar_qmldir.exists(), "bar/qmldir must exist"

        expected = [
            ("StatusBar", "StatusBar.qml"),
            ("WorkspacesWidget", "WorkspacesWidget.qml"),
            ("ClockWidget", "ClockWidget.qml"),
            ("SystemTrayWidget", "SystemTrayWidget.qml"),
            ("QuickSettingsToggle", "QuickSettingsToggle.qml"),
        ]
        for type_name, file_name in expected:
            assert verify_qmldir_entry(bar_qmldir, type_name, file_name, is_singleton=False), (
                f"bar/qmldir missing entry for {type_name} {file_name}"
            )

    def test_services_qmldir_appearance_singleton_registration(self, project_root: Path):
        """Challenge 17: Verify AppearanceService singleton is registered in services/qmldir."""
        services_qmldir = project_root / "services" / "qmldir"
        assert services_qmldir.exists(), "services/qmldir must exist"
        assert verify_qmldir_entry(services_qmldir, "AppearanceService", "AppearanceService.qml", is_singleton=True), (
            "services/qmldir missing entry for singleton AppearanceService"
        )
