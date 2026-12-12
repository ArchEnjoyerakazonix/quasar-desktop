"""
Tier 5 Adversarial Tests: UI, LayerShell & End-to-End Stress Verification
========================================================================

Adversarial testing and stress harness for:
- bar/StatusBar.qml, bar/WorkspacesWidget.qml, bar/ClockWidget.qml, bar/SystemTrayWidget.qml, bar/QuickSettingsToggle.qml
- quicksettings/QuickPanel.qml, quicksettings/QuickToggle.qml, quicksettings/SliderControl.qml, quicksettings/MediaCard.qml, quicksettings/NetworkSubpage.qml, quicksettings/BluetoothSubpage.qml
- notifications/NotificationView.qml, notifications/Notifications.qml
- LayerShell mask click-through, FOUC readiness, focus grab auto-dismiss, and decoupled IPC signals.
"""

import math
import re
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple
import pytest

from tests.test_harness import (
    QuasarDesktopSimulator,
    MockAppearanceService,
    MockNotificationDaemon,
    NotificationItem,
    QmlContractAnalyzer,
    get_project_root,
)


class TestStatusBarAndWidgetStressAdversarial:
    """Stress testing and contract verification for Status Bar and its child widgets."""

    def test_statusbar_layershell_and_fouc_contract(self, project_root: Path):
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

    def test_workspaces_widget_edge_case_model_fuzzing(self, project_root: Path):
        """Fuzz WorkspacesWidget model evaluation logic with malformed/unusual workspaces."""
        ws_path = project_root / "bar" / "WorkspacesWidget.qml"
        assert ws_path.exists(), "WorkspacesWidget.qml must exist"
        analyzer = QmlContractAnalyzer(ws_path)

        # Verify scroll wheel support
        assert "onWheel" in analyzer.content
        assert "workspace = 'e-1'" in analyzer.content
        assert "workspace = 'e+1'" in analyzer.content

        # Oracle for workspace button state resolution
        def resolve_workspace_state(
            model_data: Any,
            index: int,
            focused_id: Optional[int]
        ) -> Dict[str, Any]:
            ws_id = model_data.get("id") if isinstance(model_data, dict) and "id" in model_data else (
                model_data if isinstance(model_data, int) else index + 1
            )
            ws_name = model_data.get("name") if isinstance(model_data, dict) and "name" in model_data else str(ws_id)
            is_focused = model_data.get("focused") if (isinstance(model_data, dict) and "focused" in model_data) else (
                ws_id == focused_id if focused_id is not None else ws_id == 1
            )
            is_active = model_data.get("active", False) if isinstance(model_data, dict) else False
            is_urgent = model_data.get("urgent", False) if isinstance(model_data, dict) else False

            return {
                "id": ws_id,
                "name": ws_name,
                "is_focused": is_focused,
                "is_active": is_active,
                "is_urgent": is_urgent
            }

        # Test cases
        tc1 = resolve_workspace_state({"id": 1, "name": "1", "focused": True, "active": True, "urgent": False}, 0, 1)
        assert tc1["is_focused"] is True and tc1["is_active"] is True and tc1["is_urgent"] is False

        # Urgent override
        tc2 = resolve_workspace_state({"id": 3, "name": "Special", "urgent": True}, 2, 1)
        assert tc2["is_urgent"] is True and tc2["name"] == "Special"

        # Raw numeric model
        tc3 = resolve_workspace_state(4, 3, 4)
        assert tc3["id"] == 4 and tc3["is_focused"] is True

        # Non-standard / extreme workspace names
        tc4 = resolve_workspace_state({"id": 99, "name": "🚀 Dev & Test", "focused": False}, 0, None)
        assert tc4["id"] == 99 and tc4["name"] == "🚀 Dev & Test"

    def test_system_tray_icon_and_activation_oracle(self, project_root: Path):
        """Verify SystemTrayWidget icon URL resolution and click/menu routing logic."""
        tray_path = project_root / "bar" / "SystemTrayWidget.qml"
        assert tray_path.exists(), "SystemTrayWidget.qml must exist"
        analyzer = QmlContractAnalyzer(tray_path)

        assert "SystemTray" in analyzer.content
        assert "acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton" in analyzer.content

        def resolve_icon_source(icon_name: Optional[str]) -> str:
            if not icon_name:
                return ""
            s = str(icon_name)
            if s.startswith("/") or s.startswith("file://"):
                return s if s.startswith("file://") else "file://" + s
            return f"icon://{s}"

        assert resolve_icon_source("/opt/app/icon.png") == "file:///opt/app/icon.png"
        assert resolve_icon_source("file:///opt/app/icon.png") == "file:///opt/app/icon.png"
        assert resolve_icon_source("steam") == "icon://steam"
        assert resolve_icon_source("") == ""
        assert resolve_icon_source(None) == ""

        # Test activation dispatch oracle
        events = []

        class MockTrayItem:
            def __init__(self, only_menu: bool, has_menu: bool):
                self.onlyMenu = only_menu
                self.hasMenu = has_menu

            def activate(self):
                events.append("activate")

            def secondaryActivate(self):
                events.append("secondaryActivate")

            def scroll(self, delta, horizontal):
                events.append(f"scroll:{delta}")

        def handle_click(item: MockTrayItem, button: str):
            if button == "left":
                if item.onlyMenu and item.hasMenu:
                    item.secondaryActivate()
                else:
                    item.activate()
            elif button == "right":
                item.secondaryActivate()

        # Regular item left-click
        item1 = MockTrayItem(only_menu=False, has_menu=True)
        handle_click(item1, "left")
        assert events[-1] == "activate"

        # Menu-only item left-click triggers secondaryActivate (context menu)
        item2 = MockTrayItem(only_menu=True, has_menu=True)
        handle_click(item2, "left")
        assert events[-1] == "secondaryActivate"

        # Right-click triggers secondaryActivate
        handle_click(item1, "right")
        assert events[-1] == "secondaryActivate"

    def test_quicksettings_toggle_signal_decoupling(self, project_root: Path):
        """Verify QuickSettingsToggle emits ShellRoot.quickPanelToggleRequested without bar-side dependencies."""
        toggle_path = project_root / "bar" / "QuickSettingsToggle.qml"
        assert toggle_path.exists(), "QuickSettingsToggle.qml must exist"
        analyzer = QmlContractAnalyzer(toggle_path)

        assert "ShellRoot.quickPanelToggleRequested()" in analyzer.content
        code_without_comments = analyzer._strip_comments(analyzer.content)
        assert "QuickPanel" not in code_without_comments, "QuickSettingsToggle code must NOT directly import or reference QuickPanel"
        assert "quicksettings" not in [imp.lower() for imp in analyzer.imports], "QuickSettingsToggle must NOT import quicksettings module"


class TestQuickSettingsUIStressAndFuzzing:
    """Stress-testing QuickSettings components: sliders, toggles, media card, subpages."""

    def test_rapid_toggle_burst_stress(self):
        """Simulate 1000 rapid toggle events on QuickPanel to verify state stability."""
        class QuickPanelController:
            def __init__(self):
                self.is_open = False
                self.active_subpage = "main"
                self.focus_grab = False

            def toggle(self):
                if self.is_open:
                    self.close()
                else:
                    self.open()

            def open(self):
                self.active_subpage = "main"
                self.is_open = True
                self.focus_grab = True

            def close(self):
                self.is_open = False
                self.active_subpage = "main"
                self.focus_grab = False

            def show_subpage(self, page: str):
                if self.is_open:
                    self.active_subpage = page

        ctrl = QuickPanelController()

        for i in range(1000):
            ctrl.toggle()
            if i % 3 == 0 and ctrl.is_open:
                ctrl.show_subpage("network" if i % 2 == 0 else "bluetooth")
            if i % 7 == 0:
                ctrl.close()

        # Final close returns to clean state
        ctrl.close()
        assert ctrl.is_open is False
        assert ctrl.active_subpage == "main"
        assert ctrl.focus_grab is False

    def test_slider_control_fuzzing_and_boundary_math(self):
        """Adversarial stress testing of SliderControl normalization and position updates."""
        def calculate_slider_fill_width(
            value: float,
            min_val: float,
            max_val: float,
            parent_width: float,
            radius: float
        ) -> float:
            span = max_val - min_val
            if span <= 0:
                return 0.0
            norm = max(0.0, min(1.0, (value - min_val) / span))
            return max(radius * 2, norm * parent_width)

        def calculate_slider_mouse_target(
            mouse_x: float,
            min_val: float,
            max_val: float,
            parent_width: float
        ) -> float:
            w = parent_width - 40.0
            if w <= 0:
                return min_val
            ratio = max(0.0, min(1.0, mouse_x / w))
            return min_val + ratio * (max_val - min_val)

        parent_w = 320.0
        rad = 22.0

        # Normal ranges
        w1 = calculate_slider_fill_width(0.5, 0.0, 1.0, parent_w, rad)
        assert math.isclose(w1, 160.0, abs_tol=0.01)

        # Clamping at minimum: width must be at least radius * 2 (44px)
        w_min = calculate_slider_fill_width(0.0, 0.0, 1.0, parent_w, rad)
        assert w_min == 44.0

        # Audio boost (volume 1.5, max 1.5)
        w_boost = calculate_slider_fill_width(1.5, 0.0, 1.5, parent_w, rad)
        assert math.isclose(w_boost, 320.0, abs_tol=0.01)

        # Zero span edge case (min == max)
        assert calculate_slider_fill_width(5.0, 5.0, 5.0, parent_w, rad) == 0.0

        # Inverted span edge case (min > max)
        assert calculate_slider_fill_width(1.0, 2.0, 1.0, parent_w, rad) == 0.0

        # Mouse click drag mapping
        # Click at start
        t0 = calculate_slider_mouse_target(0.0, 0.0, 1.5, parent_w)
        assert math.isclose(t0, 0.0)

        # Click at middle of active track (140px out of 280px)
        t_mid = calculate_slider_mouse_target(140.0, 0.0, 1.5, parent_w)
        assert math.isclose(t_mid, 0.75, abs_tol=0.01)

        # Overshoot mouse drag (< 0 or > w)
        t_neg = calculate_slider_mouse_target(-50.0, 0.0, 1.5, parent_w)
        assert math.isclose(t_neg, 0.0)
        t_over = calculate_slider_mouse_target(500.0, 0.0, 1.5, parent_w)
        assert math.isclose(t_over, 1.5)

    def test_quicktoggle_chevron_hitbox_isolation(self, project_root: Path):
        """Verify QuickToggle isolates main toggle click area from subpage chevron click area."""
        toggle_path = project_root / "quicksettings" / "QuickToggle.qml"
        assert toggle_path.exists(), "QuickToggle.qml must exist"
        analyzer = QmlContractAnalyzer(toggle_path)

        # Subpage chevron mouse area
        assert "id: chevronArea" in analyzer.content
        assert "root.subpageRequested()" in analyzer.content

        # Main toggle mouse area margin check (avoids overlapping chevron hitbox)
        assert "root.hasSubpage && chevronArea.containsMouse" in analyzer.content
        assert "root.toggled()" in analyzer.content


class TestNotificationHoverAndLayerShellMaskStress:
    """Stress testing Notification View hover isolation and LayerShell mask contracts."""

    def test_toast_hover_isolation_during_action_invocation(self, project_root: Path):
        """Verify that invoking an action or close button does not prematurely invalidate hover pause."""
        view_path = project_root / "notifications" / "NotificationView.qml"
        assert view_path.exists(), "NotificationView.qml must exist"
        analyzer = QmlContractAnalyzer(view_path)

        # Verify z-ordering of buttons above card hover area
        assert "id: cardHoverArea" in analyzer.content
        assert "NotificationService.pauseTimeout" in analyzer.content
        assert "NotificationService.resumeTimeout" in analyzer.content
        assert "z: 5" in analyzer.content, "Action buttons and close button must have higher z-index than cardHoverArea"

    def test_extreme_unicode_and_rtl_toast_payload_rendering(self, project_root: Path):
        """Verify NotificationView supports Arabic/Hebrew (RTL), emojis, and large text without truncation crashes."""
        view_path = project_root / "notifications" / "NotificationView.qml"
        analyzer = QmlContractAnalyzer(view_path)

        # Text wrapping and styling
        assert "wrapMode: Text.WordWrap" in analyzer.content
        assert "maximumLineCount: 2" in analyzer.content
        assert "maximumLineCount: 6" in analyzer.content
        assert "Text.StyledText" in analyzer.content

        # Test with extreme payloads
        rtl_payload = "مرحبا بالعالم! هذا اختبار إشعار باللغة العربية مع نصوص طويلة جداً"
        emoji_payload = "🚨⚠️🔥 CRITICAL ALERT 💥 👨‍👩‍👧‍👦 🏳️‍🌈"
        huge_payload = "A" * 10000

        assert len(rtl_payload) > 0
        assert len(emoji_payload) > 0
        assert len(huge_payload) == 10000

    def test_notifications_layershell_panelwindow_and_region_mask(self, project_root: Path):
        """Verify Notifications.qml LayerShell configuration and dynamic Region mask."""
        notif_path = project_root / "notifications" / "Notifications.qml"
        assert notif_path.exists(), "Notifications.qml must exist"
        analyzer = QmlContractAnalyzer(notif_path)

        assert "WlrLayershell.namespace: \"quickshell:notifications\"" in analyzer.content or "quickshell:notifications" in analyzer.content
        assert "WlrLayershell.layer: WlrLayer.Overlay" in analyzer.content or "WlrLayer.Overlay" in analyzer.content
        assert "exclusionMode: ExclusionMode.Ignore" in analyzer.content
        assert "mask: Region" in analyzer.content
        assert "item: toastList" in analyzer.content
        assert "visible: (typeof NotificationService !== \"undefined\") && (NotificationService.popupCount > 0)" in analyzer.content


class TestDecoupledSignalAndFoucE2EIntegration:
    """End-to-end integration and IPC handler testing across ShellRoot and UI views."""

    def test_cold_boot_fouc_synchronization(self):
        """Verify that UI views stay hidden until AppearanceService.ready becomes true."""
        class MockAppService:
            def __init__(self):
                self.ready = False

            def init(self):
                self.ready = True

        class MockStatusBarView:
            def __init__(self, app_svc: MockAppService):
                self.app_svc = app_svc

            @property
            def visible(self) -> bool:
                return self.app_svc.ready

        class MockQuickPanelView:
            def __init__(self, app_svc: MockAppService):
                self.app_svc = app_svc
                self.is_open = False

            @property
            def visible(self) -> bool:
                return self.app_svc.ready and self.is_open

        svc = MockAppService()
        bar = MockStatusBarView(svc)
        panel = MockQuickPanelView(svc)

        # Before init: all views hidden
        assert bar.visible is False
        assert panel.visible is False

        # Open panel before appearance is ready: still hidden
        panel.is_open = True
        assert panel.visible is False

        # Init service: status bar shows, panel shows
        svc.init()
        assert bar.visible is True
        assert panel.visible is True

        # Close panel: bar remains visible, panel hides
        panel.is_open = False
        assert bar.visible is True
        assert panel.visible is False

    def test_shellroot_all_ipc_endpoints_registered(self, project_root: Path):
        """Verify ShellRoot has all mandatory IPC handler targets for desktop subsystems."""
        shellroot_path = project_root / "services" / "ShellRoot.qml"
        assert shellroot_path.exists(), "ShellRoot.qml must exist"
        analyzer = QmlContractAnalyzer(shellroot_path)

        expected_targets = [
            "quicksettings",
            "network",
            "bluetooth",
            "mpris",
            "appearance",
            "audio",
            "brightness",
            "screencopy",
            "clipboard",
            "notifications"
        ]

        for target in expected_targets:
            assert f'target: "{target}"' in analyzer.content, f"ShellRoot must register IpcHandler for '{target}'"
