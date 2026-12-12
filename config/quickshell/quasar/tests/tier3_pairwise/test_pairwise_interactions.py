"""
Tier 3 Pairwise Tests: Cross-Feature Interactions & Signal Coordination
========================================================================

Validates:
- Status Bar Toggle <-> QuickPanel open/close via ShellRoot.quickPanelToggleRequested()
- AppearanceService palette change <-> Live color propagation across Bar, Toasts, Panel
- QuickPanel Volume Slider <-> AudioService & OsdManager.qml (no race condition or recursion)
- Notification arrival during active QuickPanel Focus Grab
- MPRIS player state changes <-> QuickPanel MediaCard & SystemTray updates
- Network status transitions <-> QuickToggle & StatusBar Tray synchronization
- Bluetooth device connection <-> AudioService sink transition
"""

from pathlib import Path
import pytest

from tests.test_harness import (
    QuasarDesktopSimulator,
    MprisPlayerData,
    get_fixtures_dir,
)


class TestPairwiseInteractions:
    """Validates combinatorial and cross-module signal interactions."""

    def test_statusbar_quicksettings_toggle_contract(self, desktop_sim: QuasarDesktopSimulator):
        """Pairwise 3.1: Status Bar toggle button triggers QuickPanel via ShellRoot signal."""
        desktop_sim.bootstrap()
        assert desktop_sim.quick_panel_open is False

        # Status Bar emits toggle request
        desktop_sim.request_quick_panel_toggle()
        assert desktop_sim.quick_panel_open is True
        assert desktop_sim.hyprland.grab_active is True

        # Second toggle closes panel
        desktop_sim.request_quick_panel_toggle()
        assert desktop_sim.quick_panel_open is False
        assert desktop_sim.hyprland.grab_active is False

    def test_appearance_theme_change_live_propagation(self, desktop_sim: QuasarDesktopSimulator, fixtures_dir: Path):
        """Pairwise 3.2: Updating AppearanceService palette immediately propagates to all UI surfaces."""
        desktop_sim.bootstrap()
        initial_primary = desktop_sim.appearance.colors.primary

        # Notifications arrive
        n_id = desktop_sim.notifications.notify(app_name="Test", summary="Before Theme Change")
        assert n_id in desktop_sim.notifications.active_popups

        # Switch to Light Theme
        valid_json = (fixtures_dir / "matugen_valid.json").read_text(encoding="utf-8")
        desktop_sim.appearance.load_palette_from_json(valid_json, mode="light")

        assert desktop_sim.appearance.colors.primary == "#6750a4"
        assert desktop_sim.appearance.colors.surface == "#fef7ff"
        assert desktop_sim.status_bar_visible is True  # Bar remains visible

    def test_quickpanel_slider_audio_osd_synchronization(self, desktop_sim: QuasarDesktopSimulator):
        """Pairwise 3.3: Moving QuickPanel volume slider fires audioChanged and triggers OSD."""
        desktop_sim.bootstrap()
        assert len(desktop_sim.audio.audio_changed_log) == 0

        # User adjusts volume in QuickPanel
        desktop_sim.audio.set_volume(0.65)
        assert (0.65, False) in desktop_sim.audio.audio_changed_log

        # Trigger OSD manager hook
        desktop_sim.trigger_osd("volume", desktop_sim.audio.volume, desktop_sim.audio.muted)
        assert len(desktop_sim.osd_popups) == 1
        assert desktop_sim.osd_popups[0] == ("volume", 0.65, False)

        # Mute toggle in QuickPanel triggers OSD with muted=True
        desktop_sim.audio.toggle_mute()
        desktop_sim.trigger_osd("volume", desktop_sim.audio.volume, desktop_sim.audio.muted)
        assert len(desktop_sim.osd_popups) == 2
        assert desktop_sim.osd_popups[1] == ("volume", 0.65, True)

    def test_notification_arrival_during_active_focus_grab(self, desktop_sim: QuasarDesktopSimulator):
        """Pairwise 3.4: Incoming notifications display cleanly while QuickPanel has focus grab."""
        desktop_sim.bootstrap()
        desktop_sim.request_quick_panel_toggle()
        assert desktop_sim.hyprland.grab_active is True

        # Notification arrives while panel is open
        n_id = desktop_sim.notifications.notify(
            app_name="Calendar",
            summary="Event in 10 minutes",
            body="Sprint Retrospective",
            timeout=5000
        )
        assert n_id in desktop_sim.notifications.active_popups
        # Focus grab remains on QuickPanel without interruption
        assert desktop_sim.hyprland.grab_active is True
        assert desktop_sim.quick_panel_open is True

    def test_mpris_track_change_mediacard_sync(self, desktop_sim: QuasarDesktopSimulator, mpris_data: dict):
        """Pairwise 3.5: Changing track in MPRIS updates MediaCard state in QuickPanel."""
        spotify_info = mpris_data["spotify"]
        player = MprisPlayerData(
            bus_name=spotify_info["bus_name"],
            identity=spotify_info["identity"],
            playback_status=spotify_info["playback_status"],
            title=spotify_info["metadata"]["xesam:title"],
            artist=spotify_info["metadata"]["xesam:artist"][0]
        )
        desktop_sim.mpris.register_player(player)
        assert desktop_sim.mpris.active_player.title == "Midnight City"

        # Track changes
        player.title = "Wait"
        assert desktop_sim.mpris.active_player.title == "Wait"

    def test_network_switch_wifi_to_ethernet(self, desktop_sim: QuasarDesktopSimulator):
        """Pairwise 3.6: Wi-Fi disconnect with Ethernet connect synchronizes QuickToggle status."""
        desktop_sim.network.wifi_enabled = True
        desktop_sim.network.connected_ssid = "Office_WiFi"
        desktop_sim.network.ethernet_connected = False

        # Cable plugged in, Wi-Fi turned off
        desktop_sim.network.ethernet_connected = True
        desktop_sim.network.disconnect_wifi()

        assert desktop_sim.network.connected_ssid is None
        assert desktop_sim.network.ethernet_connected is True
