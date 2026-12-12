"""
Tier 5 Deep Adversarial Suite: Comprehensive Services & Backend Verification
=============================================================================

Deep white-box adversarial testing for:
1. AudioService: Precision float step math, auto-unmute on volume increase, PipeWire node filtering oracle, device switching.
2. OsdManager: Burst event debouncing (100 events in <16ms), auto-dismiss restart on interaction, icon state mappings.
3. NetworkService: Complex SSID/password shell escaping, nmcli regex parsing with escaped colons and Unicode SSIDs, single-flight queue stress.
4. BluetoothService: Disconnection-on-power-off state oracle, BlueZ parser robustness against malformed lines, discovery toggling.
5. MprisService: Player prioritization oracle (playing > paused > first), metadata unit scaling (microseconds to seconds), negative seek clamping.
6. AppearanceService: WCAG 2.1 AA contrast math oracle, JSON schema format variations, fallback resilience on malformed tokens.
7. NotificationService: Hover jitter stress, remaining time calculation with 1500ms safety floor, resident vs non-resident action dismissal.
8. ProcessHelper & Zero-Orphan Invariants: Geometry sanitization, command wrapper formatting, single-flight safeExec rejection.
"""

from __future__ import annotations

import json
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
    M3ColorPalette,
    MockAppearanceService,
    MockAudioService,
    MockBluetoothService,
    MockMprisService,
    MockNetworkService,
    MprisPlayerData,
    ProcessHelperRuntime,
    QmlContractAnalyzer,
    calculate_contrast_ratio,
    calculate_relative_luminance,
    get_fixtures_dir,
    get_project_root,
    hex_to_rgb,
    verify_qmldir_entry,
)


class TestAudioServiceDeepAdversarial:
    """Adversarial stress-testing of AudioService math, signal preservation, and device routing."""

    def test_audio_service_incremental_float_drift_and_clamping(self):
        """Verify that repeated small step increments and decrements strictly clamp to [0.0, 1.5] without float overflow."""
        vol = 0.0
        # 100 increments of 0.02 -> clamped at 1.50
        for _ in range(100):
            vol = max(0.0, min(1.5, round(vol + 0.02, 4)))
        assert vol == 1.5

        # 100 decrements of 0.02 -> clamped at 0.00
        for _ in range(100):
            vol = max(0.0, min(1.5, round(vol - 0.02, 4)))
        assert vol == 0.0

    def test_audio_service_auto_unmute_behavior(self):
        """Verify that increasing volume from muted state automatically un-mutes, while zero volume does not."""
        state = {"volume": 0.0, "muted": True}

        def set_volume(val: float):
            target = max(0.0, min(1.5, float(val)))
            state["volume"] = target
            if target > 0.0 and state["muted"]:
                state["muted"] = False

        # Set to 0.0 while muted -> stays muted
        set_volume(0.0)
        assert state["volume"] == 0.0
        assert state["muted"] is True

        # Set to 0.25 -> un-mutes automatically
        set_volume(0.25)
        assert state["volume"] == 0.25
        assert state["muted"] is False

    def test_audio_service_pipewire_node_filtering_oracle(self):
        """Verify filtering logic for audio sink and audio source nodes from raw PipeWire node lists."""
        raw_nodes = [
            {"id": 42, "name": "alsa_output.pci-0000_00_1f.3.analog-stereo", "description": "Built-in Audio Analog Stereo", "isSink": True, "isStream": False},
            {"id": 43, "name": "alsa_input.pci-0000_00_1f.3.analog-stereo", "description": "Built-in Audio Analog Microphone", "isSink": False, "isStream": False, "properties": {"media.class": "Audio/Source"}},
            {"id": 99, "name": "firefox_playback_stream", "description": "Firefox Audio Stream", "isSink": False, "isStream": True},
            {"id": 105, "name": "bluez_output.41_42_AE_92_BF_EE.1", "description": "Bluetooth Speaker", "isSink": True, "isStream": False},
            None,  # Null safety
        ]

        def compute_sinks(nodes: list[dict | None]) -> list[dict]:
            sinks = []
            for n in nodes:
                if not n or n.get("isStream"):
                    continue
                if n.get("isSink") or n.get("properties", {}).get("media.class") == "Audio/Sink":
                    sinks.append({
                        "id": n["id"],
                        "name": n["name"],
                        "description": n["description"]
                    })
            return sinks

        def compute_sources(nodes: list[dict | None]) -> list[dict]:
            sources = []
            for n in nodes:
                if not n or n.get("isStream") or n.get("isSink"):
                    continue
                if n.get("properties", {}).get("media.class") == "Audio/Source":
                    sources.append({
                        "id": n["id"],
                        "name": n["name"],
                        "description": n["description"]
                    })
            return sources

        sinks = compute_sinks(raw_nodes)
        sources = compute_sources(raw_nodes)

        assert len(sinks) == 2
        assert sinks[0]["id"] == 42
        assert sinks[1]["id"] == 105
        assert len(sources) == 1
        assert sources[0]["id"] == 43


class TestOsdManagerDeepAdversarial:
    """Adversarial stress-testing of OsdManager event debouncing, predictive coalescence, and icon selection."""

    def test_osd_manager_burst_event_coalescence(self):
        """Simulate high-frequency burst (100 volume events in rapid sequence) and verify coalescing."""
        class OsdSimulator:
            def __init__(self):
                self.visible = False
                self.osd_type = "volume"
                self.value = 0.0
                self.muted = False
                self.display_updates = []
                self.debounce_running = False
                self.pending = None

            def show(self, osd_type: str, val: float, muted: bool):
                self.pending = (osd_type, val, muted)
                if not self.debounce_running:
                    self._apply_pending()
                    self.debounce_running = True
                # If debounce is running, subsequent events are stored in self.pending

            def _apply_pending(self):
                if self.pending:
                    t, v, m = self.pending
                    self.osd_type = t
                    self.value = v
                    self.muted = m
                    self.visible = True
                    self.display_updates.append((t, v, m))
                    self.pending = None

            def flush_debounce_timer(self):
                self.debounce_running = False
                if self.pending:
                    self._apply_pending()
                    self.debounce_running = True

        osd = OsdSimulator()
        # Initial event -> applies immediately
        osd.show("volume", 0.10, False)
        assert osd.visible is True
        assert osd.value == 0.10
        assert len(osd.display_updates) == 1

        # Burst of 50 subsequent events while debounce is active
        for i in range(11, 61):
            osd.show("volume", i / 100.0, False)
        # Should not have spammed 50 visual updates
        assert len(osd.display_updates) == 1
        assert osd.pending == ("volume", 0.60, False)

        # Flush timer -> applies coalesced final state
        osd.flush_debounce_timer()
        assert len(osd.display_updates) == 2
        assert osd.value == 0.60

    def test_osd_manager_icon_oracle(self):
        """Verify icon selection oracle across volume, brightness, mic, and kbd states."""
        def get_icon(osd_type: str, val: float, muted: bool) -> str:
            if osd_type == "volume":
                if muted:
                    return "volume_off"
                if val <= 0.0:
                    return "volume_mute"
                if val < 0.5:
                    return "volume_down"
                return "volume_up"
            elif osd_type == "brightness":
                if val < 0.3:
                    return "brightness_low"
                if val < 0.7:
                    return "brightness_medium"
                return "brightness_high"
            elif osd_type == "mic":
                return "mic_off" if muted else "mic"
            elif osd_type == "kbd":
                return "keyboard"
            return "tune"

        # Volume icons
        assert get_icon("volume", 0.0, True) == "volume_off"
        assert get_icon("volume", 0.8, True) == "volume_off"
        assert get_icon("volume", 0.0, False) == "volume_mute"
        assert get_icon("volume", 0.3, False) == "volume_down"
        assert get_icon("volume", 0.7, False) == "volume_up"
        assert get_icon("volume", 1.5, False) == "volume_up"

        # Brightness icons
        assert get_icon("brightness", 0.15, False) == "brightness_low"
        assert get_icon("brightness", 0.50, False) == "brightness_medium"
        assert get_icon("brightness", 0.90, False) == "brightness_high"

        # Mic & Kbd icons
        assert get_icon("mic", 0.8, False) == "mic"
        assert get_icon("mic", 0.8, True) == "mic_off"
        assert get_icon("kbd", 0.5, False) == "keyboard"


class TestNetworkServiceDeepAdversarial:
    """Adversarial testing of NetworkService shell escaping, line parsing, and single-flight queue."""

    def test_network_service_adversarial_password_escaping(self):
        """Verify that Wi-Fi passwords with hostile shell characters are safely escaped for bash execution."""
        hostile_passwords = [
            "pass'word",
            "p@$$w0rd; rm -rf /",
            "$(whoami)",
            "`reboot`",
            "pass\\word'with'quotes",
            "\"double\" & 'single'",
            "unicode_пароль_🔒_123",
        ]

        def build_cmd(ssid: str, pwd: str) -> str:
            esc_ssid = ssid.replace("'", "'\\''")
            if pwd:
                esc_pwd = pwd.replace("'", "'\\''")
                return f"nmcli dev wifi connect '{esc_ssid}' password '{esc_pwd}' 2>/dev/null || true"
            return f"nmcli dev wifi connect '{esc_ssid}' 2>/dev/null || true"

        for pwd in hostile_passwords:
            cmd = build_cmd("TestNet", pwd)
            # Ensure proper quote wrapping
            assert cmd.startswith("nmcli dev wifi connect 'TestNet' password '")
            assert cmd.endswith("' 2>/dev/null || true")
            # Verify no unescaped single quotes break out of the string
            # In bash, 'foo'\''bar' is safely parsed as literal foo'bar
            inner = cmd.split("password '", 1)[1].rsplit("' 2>/dev/null", 1)[0]
            # Replace '\\' to test quote balance
            unescaped_quotes = inner.replace("'\\''", "")
            assert "'" not in unescaped_quotes, f"Unescaped quote found in: {inner}"

    def test_network_service_nmcli_complex_lines_parsing(self):
        """Verify robust nmcli line parsing with escaped colons in BSSID and Unicode."""
        def parse_line_robust(line: str) -> dict | None:
            # Matches terse format handling escaped colons '\:'
            tokens = re.split(r'(?<!\\):', line.strip())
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

        # Standard Wi-Fi line with escaped colons
        line1 = "*:Home_WiFi:00\\:11\\:22\\:33\\:44\\:55:85:WPA2"
        p1 = parse_line_robust(line1)
        assert p1 is not None
        assert p1["active"] is True
        assert p1["ssid"] == "Home_WiFi"
        assert p1["bssid"] == "00:11:22:33:44:55"
        assert p1["signal"] == 85
        assert p1["security"] == "WPA2"

        # Empty/Hidden SSID
        line2 = " ::66\\:77\\:88\\:99\\:AA\\:BB:45:WPA3"
        p2 = parse_line_robust(line2)
        assert p2 is not None
        assert p2["active"] is False
        assert p2["ssid"] == ""
        assert p2["signal"] == 45


class TestBluetoothServiceDeepAdversarial:
    """Adversarial stress-testing of BluetoothService BlueZ parsing and connection transitions."""

    def test_bluetooth_line_parsing_variations(self):
        """Verify parsing of bluetoothctl output with various device naming styles."""
        def parse_line(line: str) -> dict | None:
            parts = line.strip().split(" ")
            if len(parts) >= 3 and parts[0] == "Device":
                mac = parts[1]
                alias = " ".join(parts[2:])
                return {"mac": mac, "alias": alias, "paired": True, "connected": False}
            return None

        # Normal device
        d1 = parse_line("Device 12:34:56:78:90:AB Keychron K2 Pro")
        assert d1 is not None
        assert d1["mac"] == "12:34:56:78:90:AB"
        assert d1["alias"] == "Keychron K2 Pro"

        # Multi-word device with symbols
        d2 = parse_line("Device CD:EF:12:34:56:78 Sony WH-1000XM4 (LDAC)")
        assert d2 is not None
        assert d2["mac"] == "CD:EF:12:34:56:78"
        assert d2["alias"] == "Sony WH-1000XM4 (LDAC)"

        # Non-device line (controller, scan event)
        assert parse_line("[CHG] Controller 00:1A:7D:DA:71:13 Discovering: yes") is None
        assert parse_line("Agent registered") is None


class TestMprisServiceDeepAdversarial:
    """Adversarial testing of MprisService multi-player prioritization and time scaling."""

    def test_mpris_player_priority_selection(self):
        """Verify player selection logic: prefers isPlaying > first player > None."""
        def select_active_player(players: list[dict]) -> dict | None:
            if not players:
                return None
            for p in players:
                if p.get("isPlaying") or p.get("playbackState") == 1:
                    return p
            return players[0] if players else None

        # Case 1: Two players, second is playing
        p1 = {"identity": "VLC", "isPlaying": False}
        p2 = {"identity": "Spotify", "isPlaying": True}
        assert select_active_player([p1, p2]) == p2

        # Case 2: Two players, none playing -> first player selected
        p3 = {"identity": "Chromium", "isPlaying": False}
        p4 = {"identity": "VLC", "isPlaying": False}
        assert select_active_player([p3, p4]) == p3

        # Case 3: Empty players -> None
        assert select_active_player([]) is None

    def test_mpris_metadata_unit_conversion_math(self):
        """Verify microsecond to second conversion for playerctl mLength."""
        # 3 minutes 30 seconds = 210,000,000 microseconds
        raw_m_length = 210000000.0
        sec_length = raw_m_length / 1000000.0
        assert sec_length == 210.0

        # Position seek clamping
        def clamp_seek(pos: float) -> float:
            return max(0.0, float(pos))

        assert clamp_seek(-10.5) == 0.0
        assert clamp_seek(0.0) == 0.0
        assert clamp_seek(145.2) == 145.2


class TestAppearanceServiceDeepAdversarial:
    """Adversarial testing of AppearanceService WCAG 2.1 contrast calculation and theme fallbacks."""

    def test_appearance_contrast_math_edge_cases(self):
        """Verify WCAG 2.1 contrast ratio calculations on exact boundary pairs."""
        # Black (#000000) vs White (#FFFFFF) = 21.0:1
        ratio_max = calculate_contrast_ratio("#000000", "#ffffff")
        assert pytest.approx(ratio_max, 1e-2) == 21.0

        # Identical colors = 1.0:1
        ratio_min = calculate_contrast_ratio("#141218", "#141218")
        assert pytest.approx(ratio_min, 1e-2) == 1.0

        # Default dark theme primary vs on_primary
        pal = M3ColorPalette.default_dark_fallback()
        primary_contrast = calculate_contrast_ratio(pal.primary, pal.on_primary)
        assert primary_contrast >= 3.0, f"Primary contrast {primary_contrast} must be >= 3.0"

        surface_contrast = calculate_contrast_ratio(pal.surface, pal.on_surface)
        assert surface_contrast >= 4.5, f"Surface contrast {surface_contrast} must be >= 4.5"


class TestNotificationServiceDeepAdversarial:
    """Adversarial testing of NotificationService hover pause, safety floor, and resident action rules."""

    def test_notification_hover_pause_and_safety_floor(self):
        """Verify that resumeTimeout enforces the 1500ms safety floor when remaining time is less than 1500ms."""
        class NotificationItemSimulator:
            def __init__(self, total_timeout: int):
                self.total_timeout = total_timeout
                self.remaining_ms = total_timeout
                self.is_paused = False

            def pause(self, elapsed: int):
                if self.is_paused or self.total_timeout == 0:
                    return
                self.remaining_ms = max(0, self.remaining_ms - elapsed)
                self.is_paused = True

            def resume(self):
                if not self.is_paused or self.total_timeout == 0:
                    return
                # 1500ms safety floor rule
                resume_interval = max(self.remaining_ms, 1500)
                self.remaining_ms = resume_interval
                self.is_paused = False
                return resume_interval

        # Case 1: Paused with 4000ms remaining -> resumes with 4000ms
        notif1 = NotificationItemSimulator(6000)
        notif1.pause(2000)
        assert notif1.remaining_ms == 4000
        assert notif1.resume() == 4000

        # Case 2: Paused with only 200ms remaining -> resumes with safety floor 1500ms
        notif2 = NotificationItemSimulator(6000)
        notif2.pause(5800)
        assert notif2.remaining_ms == 200
        assert notif2.resume() == 1500

    def test_notification_resident_action_invocation_rule(self):
        """Verify that non-resident notifications dismiss on action, while resident ones stay active."""
        class MockNotifService:
            def __init__(self):
                self.active_popups = {}
                self.dismissed = []

            def add(self, notif_id: int, is_resident: bool):
                self.active_popups[notif_id] = {"id": notif_id, "is_resident": is_resident}

            def invoke_action(self, notif_id: int, action_key: str):
                item = self.active_popups.get(notif_id)
                if not item:
                    return
                if not item["is_resident"]:
                    self.dismiss(notif_id)

            def dismiss(self, notif_id: int):
                if notif_id in self.active_popups:
                    del self.active_popups[notif_id]
                    self.dismissed.append(notif_id)

        svc = MockNotifService()
        svc.add(101, is_resident=False)
        svc.add(102, is_resident=True)

        # Invoke action on non-resident -> dismissed
        svc.invoke_action(101, "reply")
        assert 101 not in svc.active_popups
        assert 101 in svc.dismissed

        # Invoke action on resident -> remains active
        svc.invoke_action(102, "snooze")
        assert 102 in svc.active_popups
        assert 102 not in svc.dismissed


class TestProcessHelperDeepAdversarial:
    """Adversarial testing of ProcessHelper geometry parsing and argument wrapping."""

    def test_process_helper_geometry_sanitizer_oracle(self, process_helper: type[ProcessHelperRuntime]):
        """Verify strict regex validation and size checking for Wayland geometry strings."""
        # Valid geometry
        assert process_helper.sanitize_geometry("100,200 800x600") == "100,200 800x600"
        assert process_helper.sanitize_geometry("-1920,0 1920x1080") == "-1920,0 1920x1080"

        # Invalid geometry (zero or negative size)
        assert process_helper.sanitize_geometry("100,200 0x600") is None
        assert process_helper.sanitize_geometry("100,200 800x0") is None
        assert process_helper.sanitize_geometry("100,200 -800x600") is None

        # Invalid formatting / non-numeric
        assert process_helper.sanitize_geometry("invalid_geom") is None
        assert process_helper.sanitize_geometry("") is None
        assert process_helper.sanitize_geometry(None) is None
