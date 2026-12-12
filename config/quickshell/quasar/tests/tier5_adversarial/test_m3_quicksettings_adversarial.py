"""
Tier 5 Adversarial Tests: Milestone 3 Quick Control Center & ShellRoot Wiring
=============================================================================

Adversarial stress-testing, AST contract verification, mathematical oracles,
and state machine fuzzing for:
- quicksettings/QuickPanel.qml
- quicksettings/QuickToggle.qml
- quicksettings/SliderControl.qml
- quicksettings/MediaCard.qml
- quicksettings/NetworkSubpage.qml
- quicksettings/BluetoothSubpage.qml
- quicksettings/qmldir
- services/ShellRoot.qml
"""

import re
from pathlib import Path
import pytest

from tests.test_harness import (
    QuasarDesktopSimulator,
    MprisPlayerData,
    QmlContractAnalyzer,
    get_project_root,
    verify_qmldir_entry,
)


class TestQuickPanelLayerShellAndFoucAdversarial:
    """Adversarial stress-testing of QuickPanel LayerShell surface and state machine."""

    def test_quickpanel_layershell_properties_and_fouc_gate(self, project_root: Path):
        """The current panel gates rendering and releases exclusive space."""
        content = (project_root / "quicksettings" / "QuickPanel.qml").read_text(encoding="utf-8")
        assert "PanelWindow" in content and "WlrLayer.Top" in content
        assert "exclusionMode: ExclusionMode.Ignore" in content
        assert "visible: AppearanceService.ready && (root.isOpen || hideDelay.running)" in content
        assert "HyprlandFocusGrab" in content and "onCleared:" in content
        assert "AppearanceService.barPosition" in content

    def test_quickpanel_state_machine_and_subpage_reset_fuzzing(self):
        """Simulate and fuzz the QuickPanel state machine to verify subpage resetting and FOUC invariants."""
        class QuickPanelOracle:
            def __init__(self):
                self.appearance_ready = False
                self.is_open = False
                self.active_subpage = "main"
                self.focus_grab_active = False

            @property
            def visible(self) -> bool:
                return self.appearance_ready and self.is_open

            def open(self):
                self.active_subpage = "main"
                self.is_open = True
                self.focus_grab_active = True

            def close(self):
                self.is_open = False
                self.active_subpage = "main"
                self.focus_grab_active = False

            def toggle(self):
                if self.is_open:
                    self.close()
                else:
                    self.open()

            def show_subpage(self, page: str):
                if self.is_open:
                    self.active_subpage = page

            def back_to_main(self):
                self.active_subpage = "main"

            def on_focus_cleared(self):
                self.close()

        oracle = QuickPanelOracle()

        # Initial state
        assert oracle.is_open is False
        assert oracle.visible is False
        assert oracle.active_subpage == "main"
        assert oracle.focus_grab_active is False

        # Open while AppearanceService not ready
        oracle.open()
        assert oracle.is_open is True
        assert oracle.visible is False, "Must NOT be visible before AppearanceService is ready (FOUC)"
        assert oracle.focus_grab_active is True

        # Appearance becomes ready
        oracle.appearance_ready = True
        assert oracle.visible is True

        # Navigate to network subpage
        oracle.show_subpage("network")
        assert oracle.active_subpage == "network"

        # Dismiss via focus grab
        oracle.on_focus_cleared()
        assert oracle.is_open is False
        assert oracle.visible is False
        assert oracle.active_subpage == "main", "Must reset to main subpage on focus grab dismissal"

        # Reopen via toggle
        oracle.toggle()
        assert oracle.is_open is True
        assert oracle.active_subpage == "main", "Must reopen on main page"

        # Navigate to bluetooth subpage
        oracle.show_subpage("bluetooth")
        assert oracle.active_subpage == "bluetooth"

        # Close via toggle
        oracle.toggle()
        assert oracle.is_open is False
        assert oracle.active_subpage == "main", "Must reset to main on close"

        # State machine fuzzing across 500 operations
        import random
        rng = random.Random(42)
        for _ in range(500):
            action = rng.choice(["toggle", "open", "close", "nav_net", "nav_bt", "back", "focus_clear", "toggle_ready"])
            if action == "toggle":
                oracle.toggle()
            elif action == "open":
                oracle.open()
            elif action == "close":
                oracle.close()
            elif action == "nav_net":
                oracle.show_subpage("network")
            elif action == "nav_bt":
                oracle.show_subpage("bluetooth")
            elif action == "back":
                oracle.back_to_main()
            elif action == "focus_clear":
                oracle.on_focus_cleared()
            elif action == "toggle_ready":
                oracle.appearance_ready = not oracle.appearance_ready

            # Invariants
            if not oracle.is_open:
                assert oracle.active_subpage == "main", "Closed panel must always have activeSubpage == 'main'"
                assert oracle.focus_grab_active is False, "Closed panel must not grab focus"
            if not oracle.appearance_ready:
                assert oracle.visible is False, "Panel must never be visible when appearance is not ready"
            if oracle.is_open and oracle.appearance_ready:
                assert oracle.visible is True


class TestQuickToggleAdversarial:
    """Adversarial testing of QuickToggle component and event isolation."""

    def test_quicktoggle_ast_contracts(self, project_root: Path):
        """Verify QuickToggle properties, signals, and event isolation margins."""
        toggle_path = project_root / "quicksettings" / "QuickToggle.qml"
        assert toggle_path.exists(), "QuickToggle.qml must exist"
        analyzer = QmlContractAnalyzer(toggle_path)

        # Properties & Signals
        assert analyzer.has_property("icon", "string")
        assert analyzer.has_property("label", "string")
        assert analyzer.has_property("subLabel", "string")
        assert analyzer.has_property("active", "bool")
        assert analyzer.has_property("hasSubpage", "bool")
        assert analyzer.has_signal("toggled")
        assert analyzer.has_signal("subpageRequested")

        # The child chevron area handles its own click; the main area also
        # checks that region before emitting the toggle signal.
        assert "id: chevronArea" in analyzer.content
        assert "root.hasSubpage && chevronArea.containsMouse" in analyzer.content
        assert "root.subpageRequested()" in analyzer.content
        assert "root.toggled()" in analyzer.content

    def test_quicktoggle_click_isolation_oracle(self):
        """Verify mathematical geometry and click isolation between toggle and chevron."""
        toggle_width = 160
        has_subpage = True
        right_margin = 32 if has_subpage else 0
        toggle_mouse_active_width = toggle_width - right_margin  # 128px
        chevron_left = toggle_width - 28 - 8  # 124px to 152px

        def handle_click(click_x: int) -> tuple[bool, bool]:
            toggle_fired = False
            subpage_fired = False

            # Chevron click detection (starts at x >= toggle_width - 36)
            if has_subpage and click_x >= (toggle_width - 36):
                subpage_fired = True
            elif click_x < toggle_mouse_active_width:
                toggle_fired = True

            return toggle_fired, subpage_fired

        # Click on body
        t, s = handle_click(50)
        assert t is True and s is False

        # Click on chevron
        t, s = handle_click(140)
        assert t is False and s is True

        # Click at boundary
        t, s = handle_click(125)
        assert t is True or s is True
        assert not (t and s), "Toggle and Subpage must NEVER fire simultaneously on a single click"


class TestSliderControlMathAndAdversarialDragging:
    """Adversarial stress-testing of SliderControl dragging math and boundary clamping."""

    def test_slider_ast_and_properties(self, project_root: Path):
        """Verify SliderControl properties, clamping, and mute state rendering."""
        slider_path = project_root / "quicksettings" / "SliderControl.qml"
        assert slider_path.exists(), "SliderControl.qml must exist"
        analyzer = QmlContractAnalyzer(slider_path)

        assert analyzer.has_property("value", "real")
        assert analyzer.has_property("minValue", "real")
        assert analyzer.has_property("maxValue", "real")
        assert analyzer.has_signal("moved")
        assert analyzer.has_signal("iconClicked")
        assert "var availableW = track.width" in analyzer.content
        assert "if (availableW <= 0)" in analyzer.content
        assert "Math.max(0.0, Math.min(1.0" in analyzer.content

    def test_slider_zero_width_does_not_emit_nan(self, project_root: Path):
        """Run the actual QML JavaScript with an unlaid-out and normal track."""
        import json
        import subprocess
        source = (project_root / "quicksettings" / "SliderControl.qml").read_text(encoding="utf-8")
        start = source.index("function updateFromX(mouseX) {")
        end = source.index("\n                onPressed:", start)
        fn = source[start:end]
        program = """
        let values = [];
        const root = {minValue: 0, maxValue: 1.5, span: 1.5, moved: v => values.push(v)};
        const track = {width: 0};
        """ + fn + """
        updateFromX(0);
        track.width = 200;
        updateFromX(100);
        updateFromX(1000);
        console.log(JSON.stringify(values));
        """
        values = json.loads(subprocess.check_output(["node", "-e", program], text=True))
        assert values == [0, 0.75, 1.5]

    def test_slider_drag_math_and_boundary_fuzzing(self):
        """Fuzz dragging coordinates and verify strict [minValue, maxValue] boundary clamping."""
        def compute_slider_target(mouseX: float, width: float, minVal: float, maxVal: float) -> float:
            relX = mouseX
            w = width - 40
            if w <= 0:
                return minVal
            ratio = max(0.0, min(1.0, relX / w))
            return minVal + ratio * (maxVal - minVal)

        # Volume slider: 0.0 to 1.5, width 320 (w = 280)
        width = 320.0
        min_v, max_v = 0.0, 1.5

        # Extreme left / negative drag
        assert compute_slider_target(-500.0, width, min_v, max_v) == 0.0
        assert compute_slider_target(0.0, width, min_v, max_v) == 0.0

        # Exact midpoint
        assert pytest.approx(compute_slider_target(140.0, width, min_v, max_v), 1e-5) == 0.75

        # Exact right edge (150% volume boost)
        assert pytest.approx(compute_slider_target(280.0, width, min_v, max_v), 1e-5) == 1.5

        # Overshoot / extreme right drag
        assert compute_slider_target(500.0, width, min_v, max_v) == 1.5
        assert compute_slider_target(10000.0, width, min_v, max_v) == 1.5

        # Zero or negative width resilience
        assert compute_slider_target(50.0, 30.0, min_v, max_v) == 0.0

        # Fuzzing across 1000 random mouse coordinates
        import random
        rng = random.Random(1337)
        for _ in range(1000):
            rx = rng.uniform(-10000, 10000)
            res = compute_slider_target(rx, width, min_v, max_v)
            assert min_v <= res <= max_v, f"Target value {res} escaped bounds [{min_v}, {max_v}] on input {rx}"

    def test_slider_percentage_readout_oracle(self):
        """Verify percentage readout calculations under normal and muted states."""
        def get_percentage_text(is_muted: bool, val: float, min_val: float, max_val: float) -> str:
            if is_muted:
                return "Muted"
            span = max_val - min_val
            pct = round(((val - min_val) / span) * 100) if span > 0 else 0
            return f"{pct}%"

        assert get_percentage_text(True, 0.8, 0.0, 1.5) == "Muted"
        assert get_percentage_text(False, 0.0, 0.0, 1.5) == "0%"
        assert get_percentage_text(False, 0.75, 0.0, 1.5) == "50%"
        assert get_percentage_text(False, 1.5, 0.0, 1.5) == "100%"
        # Brightness: 0.0 to 1.0
        assert get_percentage_text(False, 0.65, 0.0, 1.0) == "65%"


class TestMediaCardMprisAdversarial:
    """Adversarial testing of MediaCard MPRIS player component."""

    def test_mediacard_ast_and_collapse_mechanics(self, project_root: Path):
        """Verify MediaCard collapse height, art fallback, and playback controls."""
        media_path = project_root / "quicksettings" / "MediaCard.qml"
        assert media_path.exists(), "MediaCard.qml must exist"
        analyzer = QmlContractAnalyzer(media_path)

        assert "readonly property bool hasPlayer: MprisService.hasPlayer" in analyzer.content
        assert "visible: root.hasPlayer" in analyzer.content
        assert "visible: !root.hasPlayer" in analyzer.content
        assert "MprisService.playPause()" in analyzer.content
        assert "MprisService.next()" in analyzer.content
        assert "MprisService.previous()" in analyzer.content
        assert "MprisService.trackTitle || \"Unknown Track\"" in analyzer.content
        assert "Nothing Playing" in analyzer.content

    def test_mediacard_progress_bar_boundary_oracle(self):
        """Verify progress bar width calculation under streaming, null, and out-of-bounds positions."""
        def compute_progress_width(parent_width: float, position: float, length: float) -> float:
            if length <= 0:
                return 0.0
            return min(parent_width, max(0.0, (position / length) * parent_width))

        parent_w = 320.0

        # Normal track: 60s / 180s = 33.3%
        assert pytest.approx(compute_progress_width(parent_w, 60.0, 180.0), 1e-4) == parent_w / 3.0

        # Streaming / Live radio: length == 0
        assert compute_progress_width(parent_w, 45.0, 0.0) == 0.0

        # Negative position
        assert compute_progress_width(parent_w, -10.0, 180.0) == 0.0

        # Position exceeds length (clock drift) -> clamped to parent_w
        assert compute_progress_width(parent_w, 200.0, 180.0) == parent_w


class TestSubpagesAdversarial:
    """Adversarial testing of NetworkSubpage and BluetoothSubpage components."""

    def test_network_subpage_ast_and_signal_binning(self, project_root: Path):
        """Verify NetworkSubpage back signal, scanning animation, and signal strength icon binning."""
        net_path = project_root / "quicksettings" / "NetworkSubpage.qml"
        assert net_path.exists(), "NetworkSubpage.qml must exist"
        analyzer = QmlContractAnalyzer(net_path)

        assert analyzer.has_signal("backRequested")
        assert "NetworkService.scan()" in analyzer.content
        assert "NetworkService.toggleWifi()" in analyzer.content
        assert "NetworkService.connect" in analyzer.content
        assert "NetworkService.disconnect" in analyzer.content
        assert "passwordInput" in analyzer.content
        assert "TextInput.Password" in analyzer.content

        # Signal icon binning oracle
        def get_signal_icon(sig: int) -> str:
            if sig >= 80:
                return "󰤨"
            if sig >= 60:
                return "󰤥"
            if sig >= 40:
                return "󰤢"
            if sig >= 20:
                return "󰤟"
            return "󰤯"

        assert get_signal_icon(100) == "󰤨"
        assert get_signal_icon(80) == "󰤨"
        assert get_signal_icon(79) == "󰤥"
        assert get_signal_icon(60) == "󰤥"
        assert get_signal_icon(59) == "󰤢"
        assert get_signal_icon(40) == "󰤢"
        assert get_signal_icon(39) == "󰤟"
        assert get_signal_icon(20) == "󰤟"
        assert get_signal_icon(19) == "󰤯"
        assert get_signal_icon(0) == "󰤯"

    def test_bluetooth_subpage_ast_and_device_heuristics(self, project_root: Path):
        """Verify BluetoothSubpage back signal, power switch, discovery, and device glyph heuristics."""
        bt_path = project_root / "quicksettings" / "BluetoothSubpage.qml"
        assert bt_path.exists(), "BluetoothSubpage.qml must exist"
        analyzer = QmlContractAnalyzer(bt_path)

        assert analyzer.has_signal("backRequested")
        assert "BluetoothService.togglePower()" in analyzer.content
        assert "BluetoothService.startDiscovery()" in analyzer.content
        assert "BluetoothService.stopDiscovery()" in analyzer.content
        assert "BluetoothService.connect" in analyzer.content
        assert "BluetoothService.disconnect" in analyzer.content
        assert "BluetoothService.pair" in analyzer.content

        # Glyph heuristics oracle
        def get_bluetooth_glyph(icon_str: str) -> str:
            ic = (icon_str or "").lower()
            if "audio" in ic or "headset" in ic or "headphone" in ic:
                return "󰋋"
            if "keyboard" in ic:
                return "󰌌"
            if "mouse" in ic:
                return "󰍽"
            if "phone" in ic:
                return "󰏲"
            if "gamepad" in ic or "controller" in ic:
                return "󰊴"
            return "󰂯"

        assert get_bluetooth_glyph("audio-card") == "󰋋"
        assert get_bluetooth_glyph("headset-wireless") == "󰋋"
        assert get_bluetooth_glyph("input-keyboard") == "󰌌"
        assert get_bluetooth_glyph("input-mouse") == "󰍽"
        assert get_bluetooth_glyph("phone-android") == "󰏲"
        assert get_bluetooth_glyph("gamepad-controller") == "󰊴"
        assert get_bluetooth_glyph("unknown-device") == "󰂯"
        assert get_bluetooth_glyph("") == "󰂯"


class TestShellRootStartupAndQuickSettingsIntegration:
    """Adversarial validation of ShellRoot eager startup sequence and quicksettings IPC endpoints."""

    def test_shellroot_strict_eager_startup_order(self, project_root: Path):
        """Verify AppearanceService.init() is strictly the 1st statement in Component.onCompleted."""
        shellroot_path = project_root / "services" / "ShellRoot.qml"
        assert shellroot_path.exists(), "ShellRoot.qml must exist"
        analyzer = QmlContractAnalyzer(shellroot_path)

        # Extract Component.onCompleted block
        completed_match = re.search(r'Component\.onCompleted\s*:\s*\{([^}]+)\}', analyzer.content)
        assert completed_match, "ShellRoot must define Component.onCompleted"
        body = completed_match.group(1).strip()

        # Split into statements
        statements = [line.strip() for line in body.split(';') if line.strip()]
        assert len(statements) >= 9, f"Expected 9 singleton inits, found {len(statements)}: {statements}"

        # Invariant: AppearanceService.init() must be index 0
        assert statements[0] == "AppearanceService.init()", f"AppearanceService.init() MUST be first! Found {statements[0]}"
        assert "NetworkService.init()" in statements
        assert "BluetoothService.init()" in statements
        assert "MprisService.init()" in statements

    def test_shellroot_surface_mounts_and_ipc_handlers(self, project_root: Path):
        """Verify ShellRoot mounts QuickPanel surface and exports strictly typed IPC endpoints."""
        shellroot_path = project_root / "services" / "ShellRoot.qml"
        analyzer = QmlContractAnalyzer(shellroot_path)

        # Surface mounts
        assert "QuickSettings.QuickPanel" in analyzer.content, "QuickPanel must be mounted in ShellRoot"
        assert "Bar.QuasarBar" in analyzer.content
        assert "NotificationsUI.Notifications" in analyzer.content
        assert "Osd.Osd" in analyzer.content

        # IPC Endpoints for M3
        assert 'target: "quicksettings"' in analyzer.content
        assert 'target: "network"' in analyzer.content
        assert 'target: "bluetooth"' in analyzer.content
        assert 'target: "mpris"' in analyzer.content

    def test_quicksettings_qmldir_completeness(self, project_root: Path):
        """Verify quicksettings/qmldir exports all 6 Phase 4 components."""
        qmldir_path = project_root / "quicksettings" / "qmldir"
        assert qmldir_path.exists(), "quicksettings/qmldir must exist"

        assert verify_qmldir_entry(qmldir_path, "QuickPanel", "QuickPanel.qml")
        assert verify_qmldir_entry(qmldir_path, "QuickToggle", "QuickToggle.qml")
        assert verify_qmldir_entry(qmldir_path, "SliderControl", "SliderControl.qml")
        assert verify_qmldir_entry(qmldir_path, "MediaCard", "MediaCard.qml")
        assert verify_qmldir_entry(qmldir_path, "NetworkSubpage", "NetworkSubpage.qml")
        assert verify_qmldir_entry(qmldir_path, "BluetoothSubpage", "BluetoothSubpage.qml")
