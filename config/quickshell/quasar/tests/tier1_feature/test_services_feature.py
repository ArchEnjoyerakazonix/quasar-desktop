"""
Tier 1 Feature Tests: Services & Subprocess Safety (Phase 0, 2, 3, 4 / R3, R4)
=============================================================================

Validates:
- NetworkService Wi-Fi & Ethernet state engine
- BluetoothService BlueZ adapter & device engine
- MprisService MPRIS player tracking and controls
- AudioService Phase 4 extension preserving Phase 1 OSD signal contracts
- ProcessHelper zero-orphan execution, pdeathsig_wrapper, and single-flight safety
"""

import os
from pathlib import Path
import pytest

from tests.test_harness import (
    BluetoothDevice,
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


class TestServicesFeature:
    """Validates runtime behavior of background system services."""

    def test_network_service_state_and_toggles(self, mock_network: MockNetworkService):
        """Feature 5.1: Verify NetworkService Wi-Fi toggling and connection state."""
        assert mock_network.wifi_enabled is True
        mock_network.disconnect_wifi()
        assert mock_network.connected_ssid is None
        assert mock_network.signal_strength == 0

        mock_network.toggle_wifi()
        assert mock_network.wifi_enabled is False

    def test_bluetooth_service_device_connections(self, mock_bluetooth: MockBluetoothService, bluetooth_data: dict):
        """Feature 5.2: Verify BluetoothService device connection management."""
        for dev in bluetooth_data["devices"]:
            mock_bluetooth.devices[dev["mac"]] = BluetoothDevice(
                mac=dev["mac"],
                alias=dev["alias"],
                icon=dev["icon"],
                paired=dev["paired"],
                connected=dev["connected"]
            )

        mac = "38:18:4C:AA:BB:CC"
        assert mock_bluetooth.devices[mac].connected is True

        mock_bluetooth.disconnect_device(mac)
        assert mock_bluetooth.devices[mac].connected is False

        mock_bluetooth.connect_device(mac)
        assert mock_bluetooth.devices[mac].connected is True

    def test_mpris_service_track_navigation(self, mock_mpris: MockMprisService, mpris_data: dict):
        """Feature 5.3: Verify MprisService next/previous and position resetting."""
        spotify_info = mpris_data["spotify"]
        player = MprisPlayerData(
            bus_name=spotify_info["bus_name"],
            identity=spotify_info["identity"],
            playback_status=spotify_info["playback_status"],
            position_us=120000000
        )
        mock_mpris.register_player(player)

        mock_mpris.next()
        assert mock_mpris.active_player.position_us == 0

    def test_audio_service_phase1_osd_signal_preservation(self, mock_audio: MockAudioService):
        """Feature 5.4: Verify AudioService volume changes emit audioChanged and preserve Phase 1 OSD."""
        assert mock_audio.ready is True
        mock_audio.set_volume(0.8)
        assert (0.8, False) in mock_audio.audio_changed_log

        mock_audio.toggle_mute()
        assert (0.8, True) in mock_audio.audio_changed_log

        mock_audio.set_mic_volume(0.6)
        assert (0.6, False) in mock_audio.mic_changed_log

    def test_process_helper_zero_orphan_and_safety(self, process_helper: type[ProcessHelperRuntime]):
        """Feature 5.5: Verify ProcessHelper argument wrapping and sanitization."""
        wrapped = process_helper.wrap_command(["slurp", "-f", "%x,%y %wx%h"])
        assert wrapped[0] == process_helper.WRAPPER_PATH
        assert wrapped[1:] == ["slurp", "-f", "%x,%y %wx%h"]

        exec_cmd = process_helper.build_exec_command("wpctl set-volume @DEFAULT_AUDIO_SINK@ 0.5")
        assert exec_cmd[0] == process_helper.WRAPPER_PATH
        assert exec_cmd[1:3] == ["bash", "-c"]
        assert "exec wpctl set-volume" in exec_cmd[3]
        assert "< /dev/null" in exec_cmd[3]

        # Geometry sanitizer
        assert process_helper.sanitize_geometry("100,200 800x600") == "100,200 800x600"
        assert process_helper.sanitize_geometry("invalid_geometry") is None
        assert process_helper.sanitize_geometry("0,0 0x0") is None


class TestServicesStaticContracts:
    """Validates QML static contracts for all background services."""

    def test_audio_service_phase1_invariants(self, project_root: Path):
        """Feature 5.6: Verify AudioService.qml retains audioChanged and micChanged signals."""
        audio_path = project_root / "services" / "AudioService.qml"
        assert audio_path.exists(), "AudioService.qml must exist"
        analyzer = QmlContractAnalyzer(audio_path)
        assert analyzer.is_singleton(), "AudioService must be a singleton"
        assert analyzer.has_signal("audioChanged", min_params=2), "AudioService must export signal audioChanged(real volume, bool muted)"
        assert analyzer.has_signal("micChanged", min_params=2), "AudioService must export signal micChanged(real micVolume, bool micMuted)"
        assert analyzer.has_property("ready", "bool"), "AudioService must expose property bool ready"

    def test_osd_manager_connections_invariance(self, project_root: Path):
        """Feature 5.7: Verify OsdManager.qml subscribes to AudioService signals without breaking."""
        osd_mgr_path = project_root / "services" / "osd" / "OsdManager.qml"
        assert osd_mgr_path.exists(), "OsdManager.qml must exist"
        analyzer = QmlContractAnalyzer(osd_mgr_path)
        
        # Verify AudioService Connections block and handler bindings
        audio_conns = [c for c in analyzer.connections if c.target == "AudioService"]
        assert len(audio_conns) > 0, "OsdManager must have a Connections block targeting AudioService"
        
        audio_conn = audio_conns[0]
        assert "onAudioChanged" in audio_conn.handlers, "Connections to AudioService must handle onAudioChanged"
        assert "onMicChanged" in audio_conn.handlers, "Connections to AudioService must handle onMicChanged"
        
        # Verify handler logic invokes show() and checks AudioService.ready
        assert "show" in audio_conn.handlers["onAudioChanged"], "onAudioChanged must invoke root.show"
        assert "AudioService.ready" in audio_conn.handlers["onAudioChanged"], "onAudioChanged must check AudioService.ready"
        assert "show" in audio_conn.handlers["onMicChanged"], "onMicChanged must invoke root.show"
        assert "AudioService.ready" in audio_conn.handlers["onMicChanged"], "onMicChanged must check AudioService.ready"

    def test_process_helper_static_contracts(self, project_root: Path):
        """Feature 5.8: Static validation of services/ProcessHelper.js for zero-orphan wrappers."""
        js_path = project_root / "services" / "ProcessHelper.js"
        assert js_path.exists(), "services/ProcessHelper.js must exist"
        content = js_path.read_text(encoding="utf-8")
        
        # Verify pragma library
        assert ".pragma library" in content, "ProcessHelper.js must declare .pragma library"
        
        # Verify WRAPPER_PATH points to pdeathsig_wrapper
        assert "WRAPPER_PATH" in content, "ProcessHelper.js must define WRAPPER_PATH"
        assert "pdeathsig_wrapper" in content, "WRAPPER_PATH must resolve to pdeathsig_wrapper"
        
        # Verify wrapCommand and buildExecCommand implementation
        assert "function wrapCommand" in content, "ProcessHelper.js must implement wrapCommand"
        assert "function buildExecCommand" in content, "ProcessHelper.js must implement buildExecCommand"
        assert "exec " in content and "< /dev/null" in content, "buildExecCommand must use exec and /dev/null redirection"
        
        # Verify safeExec and sanitizeGeometry
        assert "function sanitizeGeometry" in content, "ProcessHelper.js must implement sanitizeGeometry"
        assert "function safeExec" in content, "ProcessHelper.js must implement safeExec"
        
        # Verify wrapper binary exists and is executable
        wrapper_bin = project_root / "services" / "pdeathsig_wrapper"
        assert wrapper_bin.exists(), "services/pdeathsig_wrapper binary must exist"
        assert os.access(wrapper_bin, os.X_OK), "services/pdeathsig_wrapper must be executable"
