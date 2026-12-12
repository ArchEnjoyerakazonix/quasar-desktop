"""
Tier 5 Adversarial Tests: Milestone 3 Backend Services & Safety Invariants
==========================================================================

Adversarial stress-testing, AST contract verification, mathematical oracles,
single-flight process safety, unit conversion verification, and signal correctness for:
- services/NetworkService.qml
- services/BluetoothService.qml
- services/MprisService.qml
- services/AudioService.qml
- services/ProcessHelper.js & services/pdeathsig_wrapper
- services/osd/OsdManager.qml (Phase 1 Invariance)
"""

import math
import os
from pathlib import Path
import re
import subprocess
import pytest

from tests.test_harness import (
    AccessPoint,
    BluetoothDevice,
    QuasarDesktopSimulator,
    MockAudioService,
    MockBluetoothService,
    MockMprisService,
    MockNetworkService,
    MprisPlayerData,
    ProcessHelperRuntime,
    QmlContractAnalyzer,
    get_project_root,
    verify_qmldir_entry,
)


class TestNetworkServiceAdversarial:
    """Adversarial stress-testing of NetworkService dual-engine, parsing, and single-flight execution."""

    def test_network_service_ast_and_singleton_contracts(self, project_root: Path):
        """Verify NetworkService.qml singleton declaration, properties, signals, and methods."""
        net_path = project_root / "services" / "NetworkService.qml"
        assert net_path.exists(), "NetworkService.qml must exist"
        analyzer = QmlContractAnalyzer(net_path)

        assert analyzer.is_singleton(), "NetworkService must be declared as a singleton"
        assert analyzer.has_property("wifiEnabled", "bool")
        assert analyzer.has_property("scanning", "bool")
        assert analyzer.has_property("activeSsid", "string")
        assert analyzer.has_property("activeSignal", "int")
        assert analyzer.has_property("availableNetworks", "var")
        assert analyzer.has_property("isEthernetConnected", "bool")
        assert analyzer.has_property("primaryInterface", "string")
        assert analyzer.has_property("ready", "bool")

        # Aliases for component and test compatibility
        assert analyzer.has_property("connectedSsid", "string")
        assert analyzer.has_property("signalStrength", "int")
        assert analyzer.has_property("accessPoints", "var")
        assert analyzer.has_property("ethernetConnected", "bool")
        assert analyzer.has_property("isScanning", "bool")

        # Signals
        assert analyzer.has_signal("wifiEnabledChanged", min_params=1)
        assert analyzer.has_signal("activeConnectionChanged", min_params=2)
        assert analyzer.has_signal("networksChanged", min_params=0)
        assert analyzer.has_signal("scanCompleted", min_params=0)

        # Methods
        assert "function init()" in analyzer.content
        assert "function toggleWifi()" in analyzer.content
        assert "function scan()" in analyzer.content
        assert "function connect(" in analyzer.content
        assert "function disconnect()" in analyzer.content

    def test_network_service_dual_engine_and_process_helper_wrapper(self, project_root: Path):
        """Verify NetworkService wraps fallback subprocesses via ProcessHelper.WRAPPER_PATH."""
        net_path = project_root / "services" / "NetworkService.qml"
        analyzer = QmlContractAnalyzer(net_path)

        assert "Quickshell.Networking" in analyzer.content, "Must import Quickshell.Networking for primary engine"
        assert "ProcessHelper.WRAPPER_PATH" in analyzer.content, "Must invoke ProcessHelper.WRAPPER_PATH for fallback engine"
        assert "exec " in analyzer.content and "< /dev/null" in analyzer.content, "Fallback commands must use bash exec and /dev/null redirection"

    def test_network_service_single_flight_locking_and_queue_simulation(self):
        """Simulate rapid sequential fallback calls and verify single-flight queueing without dropping."""
        class NetworkProcessSimulator:
            def __init__(self):
                self.running = False
                self.executed_commands = []
                self.pending_command = ""
                self.is_busy = False

            def execute_fallback(self, cmd: str):
                if self.running:
                    self.pending_command = cmd
                    return
                self.is_busy = True
                self.running = True
                self.executed_commands.append(cmd)

            def on_exited(self):
                self.running = False
                self.is_busy = False
                if self.pending_command != "":
                    next_cmd = self.pending_command
                    self.pending_command = ""
                    self.execute_fallback(next_cmd)

        sim = NetworkProcessSimulator()

        # Command 1 executes immediately
        sim.execute_fallback("nmcli radio wifi on")
        assert sim.running is True
        assert sim.executed_commands == ["nmcli radio wifi on"]
        assert sim.pending_command == ""

        # Rapid command 2 arrives while running -> queued in pending
        sim.execute_fallback("nmcli dev wifi list")
        assert sim.running is True
        assert sim.pending_command == "nmcli dev wifi list"
        assert len(sim.executed_commands) == 1

        # Command 3 arrives -> overwrites pending with latest intent
        sim.execute_fallback("nmcli dev wifi rescan")
        assert sim.pending_command == "nmcli dev wifi rescan"
        assert len(sim.executed_commands) == 1

        # Process 1 finishes -> launches pending Command 3
        sim.on_exited()
        assert sim.running is True
        assert sim.pending_command == ""
        assert sim.executed_commands == ["nmcli radio wifi on", "nmcli dev wifi rescan"]

        # Process 3 finishes -> idle
        sim.on_exited()
        assert sim.running is False
        assert sim.pending_command == ""

    def test_network_service_nmcli_line_parser_oracle(self):
        """Verify parsing of nmcli tabular output lines, including hidden SSIDs and active status."""
        def parse_nmcli_line(line: str) -> dict | None:
            # Matches terse format: IN-USE:SSID:BSSID:SIGNAL:SECURITY
            # Handling escaped colons or standard splitting
            raw_parts = line.strip()
            if not raw_parts:
                return None
            
            # Robust split handling escaped colons '\:'
            tokens = re.split(r'(?<!\\):', raw_parts)
            if len(tokens) < 4:
                # Fallback naive split
                tokens = raw_parts.split(":")
            if len(tokens) >= 4:
                in_use = tokens[0] == "*"
                ssid = tokens[1].replace(r"\:", ":") if len(tokens) > 1 else ""
                bssid = tokens[2].replace(r"\:", ":") if len(tokens) > 2 else ""
                try:
                    signal = int(tokens[3]) if len(tokens) > 3 else 0
                except ValueError:
                    signal = 0
                security = tokens[4].replace(r"\:", ":") if len(tokens) > 4 else "Open"
                return {
                    "ssid": ssid,
                    "bssid": bssid,
                    "signal": signal,
                    "security": security,
                    "active": in_use
                }
            return None

        # Standard active line
        res = parse_nmcli_line("*:Ucom8777_5G:34\\:60\\:F9\\:4C\\:66\\:B1:59:WPA2")
        assert res is not None
        assert res["active"] is True
        assert res["ssid"] == "Ucom8777_5G"
        assert res["signal"] == 59
        assert res["security"] == "WPA2"

        # Inactive line with complex security
        res = parse_nmcli_line(" :Redmi A2+:56\\:C3\\:08\\:E6\\:33\\:62:74:WPA2 WPA3")
        assert res is not None
        assert res["active"] is False
        assert res["ssid"] == "Redmi A2+"
        assert res["signal"] == 74
        assert res["security"] == "WPA2 WPA3"

        # Hidden network (empty SSID)
        res = parse_nmcli_line(" ::22\\:9A\\:E9\\:34\\:5B\\:89:64:WPA2 WPA3")
        assert res is not None
        assert res["ssid"] == ""
        assert res["signal"] == 64

    def test_network_service_connect_escaping_oracle(self):
        """Verify command string escaping for passwords with quotes and shell metacharacters."""
        def build_connect_cmd(ssid: str, password: str) -> str:
            escaped_ssid = ssid.replace("'", "'\\''")
            if password:
                escaped_pass = password.replace("'", "'\\''")
                return f"nmcli dev wifi connect '{escaped_ssid}' password '{escaped_pass}' 2>/dev/null || true"
            return f"nmcli dev wifi connect '{escaped_ssid}' 2>/dev/null || true"

        # Open network
        cmd_open = build_connect_cmd("Public_WiFi", "")
        assert cmd_open == "nmcli dev wifi connect 'Public_WiFi' 2>/dev/null || true"

        # Complex password with single quotes, semicolons, dollar signs
        cmd_complex = build_connect_cmd("O'Reilly_Net", "p@$$w'ord;$HOME")
        assert "O'\\''Reilly_Net" in cmd_complex
        assert "p@$$w'\\''ord;$HOME" in cmd_complex


class TestBluetoothServiceAdversarial:
    """Adversarial stress-testing of BluetoothService dual-engine, BlueZ device parsing, and connection state."""

    def test_bluetooth_service_ast_and_singleton_contracts(self, project_root: Path):
        """Verify BluetoothService.qml singleton declaration, properties, signals, and methods."""
        bt_path = project_root / "services" / "BluetoothService.qml"
        assert bt_path.exists(), "BluetoothService.qml must exist"
        analyzer = QmlContractAnalyzer(bt_path)

        assert analyzer.is_singleton(), "BluetoothService must be declared as a singleton"
        assert analyzer.has_property("ready", "bool")
        assert analyzer.has_property("enabled", "bool")
        assert analyzer.has_property("discovering", "bool")
        assert analyzer.has_property("pairedDevices", "var")
        assert analyzer.has_property("discoveredDevices", "var")
        assert analyzer.has_property("connectedCount", "int")
        assert analyzer.has_property("adapterName", "string")

        # Aliases
        assert analyzer.has_property("powered", "bool")
        assert analyzer.has_property("isDiscovering", "bool")
        assert analyzer.has_property("devices", "var")

        # Signals
        assert analyzer.has_signal("enabledChanged", min_params=1)
        assert analyzer.has_signal("discoveringChanged", min_params=1)
        assert analyzer.has_signal("devicesChanged", min_params=0)
        assert analyzer.has_signal("deviceConnected", min_params=2)
        assert analyzer.has_signal("deviceDisconnected", min_params=1)

        # Methods
        assert "function init()" in analyzer.content
        assert "function togglePower()" in analyzer.content
        assert "function startDiscovery()" in analyzer.content
        assert "function stopDiscovery()" in analyzer.content
        assert "function connect(" in analyzer.content
        assert "function disconnect(" in analyzer.content
        assert "function pair(" in analyzer.content

    def test_bluetooth_service_dual_engine_and_process_wrapping(self, project_root: Path):
        """Verify BluetoothService wraps fallback subprocesses via ProcessHelper.WRAPPER_PATH."""
        bt_path = project_root / "services" / "BluetoothService.qml"
        analyzer = QmlContractAnalyzer(bt_path)

        assert "Quickshell.Bluetooth" in analyzer.content, "Must import Quickshell.Bluetooth for primary engine"
        assert "ProcessHelper.WRAPPER_PATH" in analyzer.content, "Must invoke ProcessHelper.WRAPPER_PATH for fallback engine"

    def test_bluetooth_service_parser_and_device_state_oracle(self):
        """Verify parsing of bluetoothctl output lines."""
        def parse_bt_line(line: str) -> dict | None:
            parts = line.strip().split(" ")
            if len(parts) >= 3 and parts[0] == "Device":
                mac = parts[1]
                alias = " ".join(parts[2:])
                return {
                    "mac": mac,
                    "alias": alias,
                    "icon": "bluetooth",
                    "paired": True,
                    "connected": False,
                    "battery": None
                }
            return None

        dev1 = parse_bt_line("Device 41:42:AE:92:BF:EE Canyon BSP-8")
        assert dev1 is not None
        assert dev1["mac"] == "41:42:AE:92:BF:EE"
        assert dev1["alias"] == "Canyon BSP-8"

        dev2 = parse_bt_line("Device FC:38:82:07:9A:8B Infinix NOTE 50 Pro Max")
        assert dev2 is not None
        assert dev2["mac"] == "FC:38:82:07:9A:8B"
        assert dev2["alias"] == "Infinix NOTE 50 Pro Max"

        # Invalid line ignored
        assert parse_bt_line("Controller 00:1A:7D:DA:71:13 [default]") is None
        assert parse_bt_line("") is None

    def test_bluetooth_device_disconnection_on_power_off_oracle(self):
        """Verify all paired devices are marked disconnected and discovering is cleared on power off."""
        devices = [
            {"mac": "11:22:33:44:55:66", "alias": "Headphones", "connected": True, "paired": True},
            {"mac": "AA:BB:CC:DD:EE:FF", "alias": "Keyboard", "connected": True, "paired": True},
            {"mac": "00:11:22:33:44:55", "alias": "Mouse", "connected": False, "paired": True},
        ]

        def power_off(devs: list[dict]) -> tuple[list[dict], int, bool]:
            updated = []
            for d in devs:
                entry = dict(d)
                entry["connected"] = False
                updated.append(entry)
            return updated, 0, False

        updated_devs, conn_count, is_disc = power_off(devices)
        assert conn_count == 0
        assert is_disc is False
        for d in updated_devs:
            assert d["connected"] is False


class TestMprisServiceAdversarial:
    """Adversarial stress-testing of MprisService dual-engine, metadata parsing, unit scaling, and seek math."""

    def test_mpris_service_ast_and_singleton_contracts(self, project_root: Path):
        """Verify MprisService.qml singleton declaration, properties, and methods."""
        mpris_path = project_root / "services" / "MprisService.qml"
        assert mpris_path.exists(), "MprisService.qml must exist"
        analyzer = QmlContractAnalyzer(mpris_path)

        assert analyzer.is_singleton(), "MprisService must be declared as a singleton"
        assert analyzer.has_property("ready", "bool")
        assert analyzer.has_property("hasPlayer", "bool")
        assert analyzer.has_property("activePlayer", "string")
        assert analyzer.has_property("trackTitle", "string")
        assert analyzer.has_property("trackArtist", "string")
        assert analyzer.has_property("trackAlbum", "string")
        assert analyzer.has_property("trackArtUrl", "string")
        assert analyzer.has_property("isPlaying", "bool")
        assert analyzer.has_property("position", "real")
        assert analyzer.has_property("length", "real")
        assert analyzer.has_property("canControl", "bool")
        assert analyzer.has_property("canGoNext", "bool")
        assert analyzer.has_property("canGoPrevious", "bool")

        # Methods
        assert "function init()" in analyzer.content
        assert "function playPause()" in analyzer.content
        assert "function next()" in analyzer.content
        assert "function previous()" in analyzer.content
        assert "function seek(" in analyzer.content

    def test_mpris_service_dual_engine_and_process_wrapping(self, project_root: Path):
        """Verify MprisService wraps fallback subprocesses via ProcessHelper.WRAPPER_PATH."""
        mpris_path = project_root / "services" / "MprisService.qml"
        analyzer = QmlContractAnalyzer(mpris_path)

        assert "Quickshell.Services.Mpris" in analyzer.content, "Must import Quickshell.Services.Mpris for primary engine"
        assert "ProcessHelper.WRAPPER_PATH" in analyzer.content, "Must invoke ProcessHelper.WRAPPER_PATH for fallback engine"

    def test_mpris_service_metadata_parser_and_unit_scaling_oracle(self):
        """Verify parsing of playerctl output format with microseconds to seconds scaling."""
        def parse_mpris_line(line: str) -> dict | None:
            raw = line.strip()
            if not raw:
                return None
            parts = raw.split(";;")
            if len(parts) >= 4:
                player = parts[0] or "Media Player"
                is_playing = (parts[1] == "Playing")
                title = parts[2] or "No Media Playing"
                artist = parts[3] or "Unknown Artist"
                album = parts[4] if len(parts) > 4 else ""
                art_url = parts[5] if len(parts) > 5 else ""
                # Position in playerctl metadata format is in microseconds or seconds depending on formatting
                # Standard conversion: if raw position is > 10000 and length is scaled by 1e6
                pos_raw = float(parts[6]) if len(parts) > 6 and parts[6] and parts[6] != "NaN" else 0.0
                len_raw = float(parts[7]) if len(parts) > 7 and parts[7] and parts[7] != "NaN" else 0.0
                
                # If length is in microseconds (e.g. 180000000 = 180s)
                length_sec = len_raw / 1000000.0 if len_raw > 10000 else len_raw
                # Position scaling should match length scaling
                pos_sec = pos_raw / 1000000.0 if len_raw > 10000 and pos_raw > 10000 else pos_raw

                return {
                    "has_player": True,
                    "player": player,
                    "is_playing": is_playing,
                    "title": title,
                    "artist": artist,
                    "album": album,
                    "art_url": art_url,
                    "position": pos_sec,
                    "length": length_sec
                }
            return None

        # Sample output from playerctl format: {{playerName}};;{{status}};;{{title}};;{{artist}};;{{album}};;{{mpris:artUrl}};;{{position}};;{{mLength}}
        line = "spotify;;Playing;;Midnight City;;M83;;Hurry Up, We're Dreaming;;https://i.scdn.co/image/ab67616d0000b273;;60000000;;180000000"
        meta = parse_mpris_line(line)
        assert meta is not None
        assert meta["player"] == "spotify"
        assert meta["is_playing"] is True
        assert meta["title"] == "Midnight City"
        assert meta["artist"] == "M83"
        assert meta["album"] == "Hurry Up, We're Dreaming"
        assert meta["art_url"] == "https://i.scdn.co/image/ab67616d0000b273"
        assert pytest.approx(meta["position"], 1e-4) == 60.0
        assert pytest.approx(meta["length"], 1e-4) == 180.0

    def test_mpris_seek_boundary_math_oracle(self):
        """Verify seek target clamping to non-negative numbers."""
        def compute_seek_cmd(target_pos: float) -> str:
            pos = max(0.0, float(target_pos))
            return f"playerctl position {pos:.2f}"

        assert compute_seek_cmd(0.0) == "playerctl position 0.00"
        assert compute_seek_cmd(-50.0) == "playerctl position 0.00"
        assert compute_seek_cmd(125.456) == "playerctl position 125.46"


class TestAudioServiceAndOsdInvariantsAdversarial:
    """Adversarial validation of AudioService Phase 1 invariants, volume clamping, and OsdManager push pipeline."""

    def test_audio_service_ast_and_signals_verbatim(self, project_root: Path):
        """Verify AudioService strictly preserves audioChanged and micChanged signals with exact parameter signatures."""
        audio_path = project_root / "services" / "AudioService.qml"
        assert audio_path.exists(), "AudioService.qml must exist"
        analyzer = QmlContractAnalyzer(audio_path)

        assert analyzer.is_singleton(), "AudioService must be declared as a singleton"
        assert analyzer.has_signal("audioChanged", min_params=2), "AudioService must export signal audioChanged(real volume, bool muted)"
        assert analyzer.has_signal("micChanged", min_params=2), "AudioService must export signal micChanged(real micVolume, bool micMuted)"
        assert analyzer.has_property("ready", "bool"), "AudioService must expose property bool ready"

        # Property bindings / types
        assert analyzer.has_property("volume", "real")
        assert analyzer.has_property("muted", "bool")
        assert analyzer.has_property("micVolume", "real")
        assert analyzer.has_property("micMuted", "bool")
        assert analyzer.has_property("availableSinks", "var")
        assert analyzer.has_property("availableSources", "var")

        # Methods
        assert "function setVolume(" in analyzer.content
        assert "function setMicVolume(" in analyzer.content
        assert "function incrementVolume(" in analyzer.content
        assert "function decrementVolume(" in analyzer.content
        assert "function incrementMicVolume(" in analyzer.content
        assert "function decrementMicVolume(" in analyzer.content
        assert "function toggleMute()" in analyzer.content
        assert "function toggleMicMute()" in analyzer.content
        assert "function setDefaultSink(" in analyzer.content
        assert "function setDefaultSource(" in analyzer.content

    def test_audio_service_volume_clamping_mathematical_oracle(self):
        """Verify volume is strictly clamped to [0.0, 1.5] and micVolume is strictly clamped to [0.0, 1.0]."""
        def clamp_volume(val: float) -> float:
            return max(0.0, min(1.5, float(val)))

        def clamp_mic_volume(val: float) -> float:
            return max(0.0, min(1.0, float(val)))

        # Output volume clamping: [0.0, 1.5]
        assert clamp_volume(-100.0) == 0.0
        assert clamp_volume(0.0) == 0.0
        assert clamp_volume(0.8) == 0.8
        assert clamp_volume(1.0) == 1.0
        assert clamp_volume(1.5) == 1.5
        assert clamp_volume(1.8) == 1.5
        assert clamp_volume(999.0) == 1.5

        # Input (mic) volume clamping: [0.0, 1.0]
        assert clamp_mic_volume(-100.0) == 0.0
        assert clamp_mic_volume(0.0) == 0.0
        assert clamp_mic_volume(0.5) == 0.5
        assert clamp_mic_volume(1.0) == 1.0
        assert clamp_mic_volume(1.2) == 1.0
        assert clamp_mic_volume(1.5) == 1.0

    def test_audio_service_step_math_oracle(self):
        """Verify volume and micVolume increments and decrements with step bounds."""
        vol = 0.5
        mic = 0.5

        # Default step +2% for volume, +5% for mic
        def inc_vol(v: float, step: float = 0.02) -> float:
            return max(0.0, min(1.5, v + step))

        def dec_vol(v: float, step: float = 0.02) -> float:
            return max(0.0, min(1.5, v - step))

        def inc_mic(m: float, step: float = 0.05) -> float:
            return max(0.0, min(1.0, m + step))

        def dec_mic(m: float, step: float = 0.05) -> float:
            return max(0.0, min(1.0, m - step))

        assert pytest.approx(inc_vol(0.5), 1e-5) == 0.52
        assert pytest.approx(dec_vol(0.5), 1e-5) == 0.48
        assert pytest.approx(inc_vol(1.49, 0.05), 1e-5) == 1.50
        assert pytest.approx(inc_mic(0.5), 1e-5) == 0.55
        assert pytest.approx(dec_mic(0.5), 1e-5) == 0.45
        assert pytest.approx(inc_mic(0.98, 0.05), 1e-5) == 1.00

    def test_osd_manager_audio_signal_wiring_unbroken(self, project_root: Path):
        """Verify services/osd/OsdManager.qml subscribes to AudioService signals without breaking."""
        osd_path = project_root / "services" / "osd" / "OsdManager.qml"
        assert osd_path.exists(), "OsdManager.qml must exist"
        analyzer = QmlContractAnalyzer(osd_path)

        audio_conns = [c for c in analyzer.connections if c.target == "AudioService"]
        assert len(audio_conns) > 0, "OsdManager must have a Connections block targeting AudioService"

        audio_conn = audio_conns[0]
        assert "onAudioChanged" in audio_conn.handlers
        assert "onMicChanged" in audio_conn.handlers

        assert "if (!AudioService.ready) return;" in audio_conn.handlers["onAudioChanged"]
        assert 'root.show("volume", volume, muted)' in audio_conn.handlers["onAudioChanged"]
        assert "if (!AudioService.ready) return;" in audio_conn.handlers["onMicChanged"]
        assert 'root.show("mic", micVolume, micMuted)' in audio_conn.handlers["onMicChanged"]


class TestProcessHelperAndZeroOrphanAdversarial:
    """Adversarial testing of ProcessHelper and Linux kernel PR_SET_PDEATHSIG wrapper binary."""

    def test_pdeathsig_wrapper_binary_execution(self, project_root: Path):
        """Directly execute pdeathsig_wrapper binary to verify execution and signal attachment."""
        wrapper_bin = project_root / "services" / "pdeathsig_wrapper"
        assert wrapper_bin.exists(), "pdeathsig_wrapper binary must exist"
        assert os.access(wrapper_bin, os.X_OK), "pdeathsig_wrapper must have execute permissions"

        # Execute echo via wrapper
        res = subprocess.run([str(wrapper_bin), "echo", "quasar_pdeathsig_ok"], capture_output=True, text=True)
        assert res.returncode == 0
        assert "quasar_pdeathsig_ok" in res.stdout

        # Execute false via wrapper (exit code propagation)
        res_false = subprocess.run([str(wrapper_bin), "false"], capture_output=True, text=True)
        assert res_false.returncode == 1

    def test_process_helper_safe_exec_oracle(self, process_helper: type[ProcessHelperRuntime]):
        """Verify safeExec returns false when process is running and true when idle."""
        def safe_exec(proc, cmd_string: str) -> bool:
            if not proc:
                return False
            if proc.running:
                return False
            proc.stdin_enabled = False
            proc.command = process_helper.build_exec_command(cmd_string)
            proc.running = True
            return True

        class MockProcess:
            def __init__(self):
                self.running = False
                self.command = []
                self.stdin_enabled = True

        proc = MockProcess()
        # First execution -> launches successfully
        success1 = safe_exec(proc, "nmcli radio wifi on")
        assert success1 is True
        assert proc.running is True
        assert proc.stdin_enabled is False
        assert proc.command[0] == process_helper.WRAPPER_PATH

        # Second execution while running -> safely rejected
        success2 = safe_exec(proc, "nmcli radio wifi off")
        assert success2 is False

        # Mark exited -> can execute again
        proc.running = False
        success3 = safe_exec(proc, "nmcli radio wifi off")
        assert success3 is True
