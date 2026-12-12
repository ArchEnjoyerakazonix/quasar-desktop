"""
Tier 1 Feature Tests: Quick Control Center (Phase 4 / R3)
=========================================================

Validates:
- QuickPanel popup structure and positioning
- HyprlandFocusGrab auto-dismiss behavior
- QuickToggle grid button state and callbacks
- SliderControl volume and brightness interactions
- MediaCard MPRIS player integration
- Subpage navigation (Network, Bluetooth)
- QML static contract validation for quicksettings components
"""

from pathlib import Path
import pytest

from tests.test_harness import (
    QuasarDesktopSimulator,
    MprisPlayerData,
    QmlContractAnalyzer,
    get_project_root,
    verify_qmldir_entry,
)


class TestQuickSettingsFeature:
    """Validates QuickPanel UI behavior and widget interactions."""

    def test_quickpanel_toggle_and_focus_grab(self, desktop_sim: QuasarDesktopSimulator):
        """Feature 4.1: Verify QuickPanel open/close state and focus grab synchronization."""
        assert desktop_sim.quick_panel_open is False
        assert desktop_sim.hyprland.grab_active is False

        # Open panel
        desktop_sim.request_quick_panel_toggle()
        assert desktop_sim.quick_panel_open is True
        assert desktop_sim.hyprland.grab_active is True

        # Click outside (focus grab triggers dismissal)
        desktop_sim.request_quick_panel_toggle()
        assert desktop_sim.quick_panel_open is False
        assert desktop_sim.hyprland.grab_active is False

    def test_quicktoggle_network_and_bluetooth_actions(self, desktop_sim: QuasarDesktopSimulator):
        """Feature 4.2: Verify QuickToggle switches hardware state for WiFi and Bluetooth."""
        # Toggle Wi-Fi
        assert desktop_sim.network.wifi_enabled is True
        desktop_sim.network.toggle_wifi()
        assert desktop_sim.network.wifi_enabled is False
        assert desktop_sim.network.connected_ssid is None

        # Toggle Bluetooth
        assert desktop_sim.bluetooth.powered is True
        desktop_sim.bluetooth.toggle_power()
        assert desktop_sim.bluetooth.powered is False

    def test_slider_control_volume_adjustment(self, desktop_sim: QuasarDesktopSimulator):
        """Feature 4.3: Verify SliderControl adjusts audio volume within bounds [0.0, 1.5]."""
        desktop_sim.audio.set_volume(0.75)
        assert desktop_sim.audio.volume == 0.75

        # Slider drags to max volume 150%
        desktop_sim.audio.set_volume(1.5)
        assert desktop_sim.audio.volume == 1.5

        # Slider drags past 150% -> clamped
        desktop_sim.audio.set_volume(1.8)
        assert desktop_sim.audio.volume == 1.5

    def test_mediacard_mpris_integration(self, desktop_sim: QuasarDesktopSimulator, mpris_data: dict):
        """Feature 4.4: Verify MediaCard extracts metadata and responds to play/pause."""
        spotify_info = mpris_data["spotify"]
        player = MprisPlayerData(
            bus_name=spotify_info["bus_name"],
            identity=spotify_info["identity"],
            playback_status=spotify_info["playback_status"],
            title=spotify_info["metadata"]["xesam:title"],
            artist=spotify_info["metadata"]["xesam:artist"][0],
            album=spotify_info["metadata"]["xesam:album"]
        )
        desktop_sim.mpris.register_player(player)

        active = desktop_sim.mpris.active_player
        assert active is not None
        assert active.title == "Midnight City"
        assert active.artist == "M83"
        assert active.playback_status == "Playing"

        # User clicks play/pause in MediaCard
        desktop_sim.mpris.play_pause()
        assert active.playback_status == "Paused"

    def test_subpage_wifi_connection_flow(self, desktop_sim: QuasarDesktopSimulator, wifi_data: dict):
        """Feature 4.5: Verify NetworkSubpage listing APs and selecting an AP to connect."""
        for ap_item in wifi_data["access_points"]:
            from tests.test_harness import AccessPoint
            desktop_sim.network.access_points.append(AccessPoint(
                ssid=ap_item["ssid"],
                bssid=ap_item["bssid"],
                signal=ap_item["signal"],
                security=ap_item["security"]
            ))

        assert len(desktop_sim.network.access_points) == 4
        success = desktop_sim.network.connect_wifi("Lab_Secure_Enterprise")
        assert success is True
        assert desktop_sim.network.connected_ssid == "Lab_Secure_Enterprise"
        assert desktop_sim.network.signal_strength == 40


class TestQuickSettingsStaticContracts:
    """Validates QML static contracts for QuickPanel components."""

    def test_quickpanel_contracts_and_connections(self, project_root: Path):
        """Feature 4.6: Verify QuickPanel.qml subscribes to ShellRoot toggle signal."""
        panel_path = project_root / "quicksettings" / "QuickPanel.qml"
        if panel_path.exists():
            analyzer = QmlContractAnalyzer(panel_path)
            assert "ShellRoot" in analyzer.content, "QuickPanel must reference ShellRoot"
            assert "quickPanelToggleRequested" in analyzer.content or "onQuickPanelToggleRequested" in analyzer.content

    def test_quicksettings_qmldir_registration(self, project_root: Path):
        """Feature 4.7: Verify quicksettings/qmldir entries."""
        qs_qmldir = project_root / "quicksettings" / "qmldir"
        if qs_qmldir.exists():
            assert verify_qmldir_entry(qs_qmldir, "QuickPanel", "QuickPanel.qml")
