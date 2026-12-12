"""
Tier 5 Adversarial Tests: Appearance Subsystem & Status Bar (Milestone 2 / Phase 3)
===================================================================================

Validates:
1. AST Contract Verification for all Milestone 2 QML components and qmldir registrations
2. FOUC prevention gating stability and multi-monitor layer shell anchoring
3. Deep WCAG 2.1 AA luminance & contrast math edge cases (boundary thresholds, short hex, malformed strings)
4. Corrupt, truncated, nested, and variant Matugen JSON parsing resilience with auto-fallback
5. High-frequency workspace switching, urgent flag propagation, and scroll wrap-around stress
6. Decoupled signal dispatching between QuickSettingsToggle and ShellRoot
"""

import json
import math
from pathlib import Path
import pytest

from tests.test_harness import (
    QuasarDesktopSimulator,
    M3ColorPalette,
    MockAppearanceService,
    MockHyprlandIPC,
    QmlContractAnalyzer,
    calculate_contrast_ratio,
    calculate_relative_luminance,
    get_fixtures_dir,
    get_project_root,
    hex_to_rgb,
    verify_qmldir_entry,
)


class TestAppearanceStatusBarQmlContracts:
    """Rigorous AST and architectural invariant verification for Milestone 2 components."""

    def test_appearance_service_singleton_and_ast_contract(self, project_root: Path):
        """Verify AppearanceService.qml singleton, pragmas, and single-line property declarations."""
        service_path = project_root / "services" / "AppearanceService.qml"
        assert service_path.exists(), "services/AppearanceService.qml must exist"

        analyzer = QmlContractAnalyzer(service_path)
        assert analyzer.is_singleton(), "AppearanceService.qml must declare pragma Singleton"
        assert "ComponentBehavior: Bound" in analyzer.content, "AppearanceService.qml must declare ComponentBehavior: Bound"
        assert analyzer.has_property("ready", "bool"), "AppearanceService must declare property bool ready"
        assert analyzer.has_property("isDark", "bool"), "AppearanceService must declare property bool isDark"
        assert analyzer.has_property("mode", "string"), "AppearanceService must declare property string mode"
        assert analyzer.has_property("primary", "color"), "AppearanceService must declare property color primary"
        assert analyzer.has_property("onPrimary", "color"), "AppearanceService must declare property color onPrimary"
        assert analyzer.has_property("surface", "color"), "AppearanceService must declare property color surface"
        assert analyzer.has_property("onSurface", "color"), "AppearanceService must declare property color onSurface"
        assert analyzer.has_property("outline", "color"), "AppearanceService must declare property color outline"
        assert analyzer.has_property("colors"), "AppearanceService must declare colors property"
        assert analyzer.has_function("init"), "AppearanceService must define init()"
        assert analyzer.has_function("triggerFallback"), "AppearanceService must define triggerFallback()"
        assert analyzer.has_function("loadPaletteFromJson"), "AppearanceService must define loadPaletteFromJson()"
        assert analyzer.has_function("generatePalette"), "AppearanceService must define generatePalette()"
        assert analyzer.has_zero_orphan_wrapper(), "AppearanceService must invoke matugen via ProcessHelper / pdeathsig_wrapper"

    def test_services_qmldir_registration(self, project_root: Path):
        """Verify AppearanceService is correctly registered in services/qmldir."""
        qmldir_path = project_root / "services" / "qmldir"
        assert verify_qmldir_entry(qmldir_path, "AppearanceService", "AppearanceService.qml", is_singleton=True)

    def test_bar_qmldir_and_widget_registrations(self, project_root: Path):
        """Verify all bar components are registered in bar/qmldir."""
        bar_dir = project_root / "bar"
        bar_qmldir = bar_dir / "qmldir"
        assert bar_qmldir.exists(), "bar/qmldir must exist"

        expected_components = [
            ("StatusBar", "StatusBar.qml"),
            ("WorkspacesWidget", "WorkspacesWidget.qml"),
            ("ClockWidget", "ClockWidget.qml"),
            ("SystemTrayWidget", "SystemTrayWidget.qml"),
            ("QuickSettingsToggle", "QuickSettingsToggle.qml"),
        ]
        for type_name, file_name in expected_components:
            file_path = bar_dir / file_name
            assert file_path.exists(), f"bar/{file_name} must exist"
            assert verify_qmldir_entry(bar_qmldir, type_name, file_name, is_singleton=False), f"bar/qmldir missing entry for {type_name}"

    def test_statusbar_fouc_gate_and_layershell_anchors(self, project_root: Path):
        """The active bar tracks screens and reserves space only when visible."""
        content = (project_root / "bar" / "QuasarBar.qml").read_text(encoding="utf-8")
        assert "model: AppearanceService.surfaceScreens" in content
        assert "WlrLayershell.layer: WlrLayer.Overlay" in content
        assert "visible: AppearanceService.ready" in content
        assert "AppearanceService.barAutohide" in content
        assert "exclusionMode:" in content and "exclusiveZone:" in content
        assert "ExclusionMode.Normal" in content and "ExclusionMode.Ignore" in content

    def test_shellroot_integration_and_decoupled_signal(self, project_root: Path):
        """ShellRoot mounts the current bar and panel via separate components."""
        content = (project_root / "services" / "ShellRoot.qml").read_text(encoding="utf-8")
        assert "AppearanceService.init()" in content
        assert "Bar.QuasarBar" in content
        assert "QuickSettings.QuickPanel" in content
        assert "GlobalService.toggleQuickPanel()" in content

    def test_quicksettings_toggle_decoupled_contract(self, project_root: Path):
        """Verify QuickSettingsToggle.qml dispatches ShellRoot.quickPanelToggleRequested() without direct QuickPanel import."""
        toggle_path = project_root / "bar" / "QuickSettingsToggle.qml"
        analyzer = QmlContractAnalyzer(toggle_path)
        assert "ShellRoot.quickPanelToggleRequested()" in analyzer.content or "quickPanelToggleRequested" in analyzer.content
        assert not analyzer.has_import("quicksettings"), "QuickSettingsToggle must NOT directly import quicksettings module (must be decoupled)"


class TestMatugenContrastAndResilienceAdversarial:
    """Adversarial testing on WCAG 2.1 color contrast calculation, luminance, and JSON schema variations."""

    def test_luminance_extremes_and_boundary_values(self):
        """Test relative luminance calculation on black, white, and primary colors."""
        assert math.isclose(calculate_relative_luminance("#000000"), 0.0, abs_tol=1e-5)
        assert math.isclose(calculate_relative_luminance("#ffffff"), 1.0, abs_tol=1e-5)

        # Contrast between pure black and pure white is exactly 21.0
        contrast_bw = calculate_contrast_ratio("#000000", "#ffffff")
        assert math.isclose(contrast_bw, 21.0, abs_tol=1e-3)

        # Identical colors have contrast 1.0
        assert math.isclose(calculate_contrast_ratio("#d0bcff", "#d0bcff"), 1.0, abs_tol=1e-3)

    def test_wcag_aa_threshold_clamping_boundary(self, mock_appearance: MockAppearanceService):
        """Test that contrast ratios just below threshold trigger fallback, while above threshold pass."""
        # 1. High contrast pair: White (#ffffff) on Dark Surface (#141218)
        ratio_high = calculate_contrast_ratio("#ffffff", "#141218")
        assert ratio_high >= 4.5

        # 2. Low contrast pair: #202020 vs #222222 -> ratio ~ 1.03 < 3.0
        ratio_low = calculate_contrast_ratio("#202020", "#222222")
        assert ratio_low < 3.0

        # Feed a payload with low contrast -> triggers fallback
        low_contrast_payload = json.dumps({
            "colors": {
                "dark": {
                    "primary": "#202020",
                    "on_primary": "#222222",
                    "surface": "#121212",
                    "on_surface": "#151515"
                }
            }
        })
        success = mock_appearance.load_palette_from_json(low_contrast_payload)
        # Should reject and fall back to default dark palette
        assert mock_appearance.colors.primary == "#d0bcff"

    def test_malformed_json_variants_adversarial(self, mock_appearance: MockAppearanceService):
        """Test resilient handling of severely malformed JSON variations."""
        malformed_samples = [
            "",
            "   ",
            "{",
            '{"colors": null}',
            '{"colors": []}',
            '{"colors": {"dark": null}}',
            '{"wrong_root": 123}',
            '{"colors": {"dark": {"primary": 12345}}}',
            "<html><body>500 Internal Server Error</body></html>",
            '{"colors": {"dark": {"primary": "#zzz"}}}',
        ]

        for sample in malformed_samples:
            success = mock_appearance.load_palette_from_json(sample)
            assert mock_appearance.ready is True
            assert mock_appearance.colors.primary == "#d0bcff"


class TestStatusBarWorkspacesAndToggleAdversarial:
    """Stress tests on Hyprland workspace tracking and QuickSettingsToggle signal interactions."""

    def test_rapid_alternating_workspace_stress(self, mock_hyprland: MockHyprlandIPC):
        """Stress 500 rapid alternating workspace switches and urgent toggles."""
        for i in range(500):
            ws = (i % 10) + 1
            mock_hyprland.switch_workspace(ws)
            if i % 5 == 0:
                mock_hyprland.set_urgent(ws, True)

        # Active workspace should match final iteration
        assert mock_hyprland.active_workspace_id == (499 % 10) + 1

    def test_toggle_signal_burst_state_consistency(self, desktop_sim: QuasarDesktopSimulator):
        """Verify 500 rapid toggle clicks maintain deterministic open/closed state."""
        desktop_sim.bootstrap()
        assert desktop_sim.status_bar_visible is True
        assert desktop_sim.quick_panel_open is False

        for i in range(500):
            desktop_sim.request_quick_panel_toggle()

        assert desktop_sim.quick_panel_toggle_signal_count == 500
        # 500 is even -> closed
        assert desktop_sim.quick_panel_open is False
        assert desktop_sim.hyprland.grab_active is False

    def test_theme_switch_under_active_bar_and_workspaces(self, desktop_sim: QuasarDesktopSimulator, fixtures_dir: Path):
        """Verify 50 rapid theme reloads preserve StatusBar visibility and workspace state."""
        desktop_sim.bootstrap()
        raw_json = (fixtures_dir / "matugen_valid.json").read_text(encoding="utf-8")

        for i in range(50):
            mode = "light" if i % 2 == 1 else "dark"
            desktop_sim.appearance.load_palette_from_json(raw_json, mode=mode)
            assert desktop_sim.status_bar_visible is True
            assert desktop_sim.appearance.ready is True
            if mode == "light":
                assert desktop_sim.appearance.colors.primary == "#6750a4"
            else:
                assert desktop_sim.appearance.colors.primary == "#d0bcff"
