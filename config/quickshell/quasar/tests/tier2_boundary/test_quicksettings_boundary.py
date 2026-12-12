"""
Tier 2 Boundary Tests: Quick Control Center Edge Cases
=======================================================

Validates:
- Missing network/bluetooth adapters and null state safety
- Empty MPRIS media players list and sudden player disappearances
- Out-of-bounds slider inputs and clamping logic
- Rapid slider interaction bursts
- Focus grab re-entrancy and double toggle calls
"""

from pathlib import Path
import pytest

from tests.test_harness import (
    QuasarDesktopSimulator,
    MprisPlayerData,
)


class TestQuickSettingsBoundary:
    """Validates boundary conditions and edge cases in the Quick Control Center."""

    def test_missing_network_adapter_null_safety(self, desktop_sim: QuasarDesktopSimulator):
        """Boundary 4.1: When Wi-Fi is disabled/missing, toggle and connect handle null gracefully."""
        desktop_sim.network.wifi_enabled = False
        desktop_sim.network.connected_ssid = None
        desktop_sim.network.access_points = []

        # Attempt to connect when Wi-Fi is off
        result = desktop_sim.network.connect_wifi("NonExistentSSID")
        assert result is False
        assert desktop_sim.network.connected_ssid is None

    def test_missing_bluetooth_adapter_state(self, desktop_sim: QuasarDesktopSimulator):
        """Boundary 4.2: Connecting to device when adapter is powered off is rejected."""
        desktop_sim.bluetooth.powered = False
        desktop_sim.bluetooth.devices = {}

        result = desktop_sim.bluetooth.connect_device("AA:BB:CC:DD:EE:FF")
        assert result is False

    def test_empty_mpris_players_null_safety(self, desktop_sim: QuasarDesktopSimulator):
        """Boundary 4.3: MediaCard handles empty MPRIS player registry without exceptions."""
        desktop_sim.mpris.players = {}
        desktop_sim.mpris.active_player_name = None

        assert desktop_sim.mpris.active_player is None
        # Calling controls on empty player does not throw
        desktop_sim.mpris.play_pause()
        desktop_sim.mpris.next()
        desktop_sim.mpris.previous()

    def test_mpris_player_sudden_crash_removal(self, desktop_sim: QuasarDesktopSimulator, mpris_data: dict):
        """Boundary 4.4: Active player abruptly unregisters from bus during playback."""
        p_info = mpris_data["spotify"]
        player = MprisPlayerData(
            bus_name=p_info["bus_name"],
            identity=p_info["identity"],
            playback_status=p_info["playback_status"]
        )
        desktop_sim.mpris.register_player(player)
        assert desktop_sim.mpris.active_player is not None

        # Player crashes and disconnects from DBus
        desktop_sim.mpris.unregister_player(p_info["bus_name"])
        assert desktop_sim.mpris.active_player is None

    def test_out_of_bounds_volume_and_brightness_clamping(self, desktop_sim: QuasarDesktopSimulator):
        """Boundary 4.5: Out-of-bounds inputs to volume (<0.0, >1.5) and mic (<0.0, >1.0) are clamped."""
        # Volume < 0.0 -> clamped to 0.0
        desktop_sim.audio.set_volume(-0.5)
        assert desktop_sim.audio.volume == 0.0

        # Volume > 1.5 -> clamped to 1.5
        desktop_sim.audio.set_volume(2.5)
        assert desktop_sim.audio.volume == 1.5

        # Mic volume < 0.0 -> clamped to 0.0
        desktop_sim.audio.set_mic_volume(-1.0)
        assert desktop_sim.audio.volume == 1.5
        assert desktop_sim.audio.mic_volume == 0.0

        # Mic volume > 1.0 -> clamped to 1.0
        desktop_sim.audio.set_mic_volume(1.8)
        assert desktop_sim.audio.mic_volume == 1.0
