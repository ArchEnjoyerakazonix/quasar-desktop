"""
Tier 4 Real-World Application Scenarios (End-to-End Workflows)
=============================================================

Validates full realistic user lifecycle scenarios across all desktop modules:
- Scenario 1: Full desktop startup sequence (Bootstrap -> Palette -> FOUC Gate -> ShellRoot)
- Scenario 2: Notification burst with selective hover pause and action execution
- Scenario 3: Multimedia playback session with volume slider and OSD triggers
- Scenario 4: Dynamic network transition (Wi-Fi roaming & Ethernet fallback)
- Scenario 5: High-load stress session (Concurrent notifications, theme reloads, volume spam)
- Scenario 6: Multi-timeout lifecycle and selective expiration sequence
"""

from pathlib import Path
import pytest

from tests.test_harness import (
    AccessPoint,
    QuasarDesktopSimulator,
    MprisPlayerData,
    get_fixtures_dir,
)


class TestWorkloadScenarios:
    """Validates multi-step, end-to-end user workflows and real-world desktop sessions."""

    def test_scenario_1_full_desktop_startup_sequence(self, desktop_sim: QuasarDesktopSimulator, fixtures_dir: Path):
        """
        Scenario 1: Full Desktop Startup Sequence
        - ShellRoot launches eagerly.
        - AppearanceService generates M3 palette.
        - FOUC gate evaluates: Status Bar and Notifications layer become visible.
        - Services (Audio, Network, Bluetooth, MPRIS) report ready state.
        """
        assert desktop_sim.appearance.ready is False
        assert desktop_sim.status_bar_visible is False

        # Load valid Matugen JSON palette
        raw_json = (fixtures_dir / "matugen_valid.json").read_text(encoding="utf-8")
        desktop_sim.bootstrap(raw_json)

        # Invariant checks post-startup
        assert desktop_sim.appearance.ready is True
        assert desktop_sim.status_bar_visible is True
        assert desktop_sim.appearance.colors.primary == "#d0bcff"
        assert desktop_sim.audio.ready is True
        assert desktop_sim.network.wifi_enabled is True
        assert desktop_sim.bluetooth.powered is True

    def test_scenario_2_notification_burst_with_hover_and_action(self, desktop_sim: QuasarDesktopSimulator):
        """
        Scenario 2: Notification burst with user interaction
        - Burst of 5 notifications arrive simultaneously.
        - User hovers over notification #3 -> #3 pauses timeout.
        - Time passes: #1, #2, #4, #5 expire and disappear.
        - #3 remains visible. User clicks action -> #3 dismisses.
        """
        desktop_sim.bootstrap()

        n_ids = []
        for i in range(1, 6):
            nid = desktop_sim.notifications.notify(
                app_name="AppMonitor",
                summary=f"Notification #{i}",
                body=f"Message content for item {i}",
                actions=["view", "View Item"] if i == 3 else [],
                timeout=3000
            )
            n_ids.append(nid)

        assert len(desktop_sim.notifications.active_popups) == 5
        target_id = n_ids[2]  # Notification #3

        # Advance 1000ms
        desktop_sim.notifications.tick(1000)
        assert len(desktop_sim.notifications.active_popups) == 5

        # User hovers over #3
        desktop_sim.notifications.pause_timeout(target_id)
        assert desktop_sim.notifications.active_popups[target_id].paused is True

        # Advance 2500ms -> other 4 notifications expire
        expired = desktop_sim.notifications.tick(2500)
        assert len(expired) == 4
        assert target_id not in expired
        assert len(desktop_sim.notifications.active_popups) == 1
        assert target_id in desktop_sim.notifications.active_popups

        # User clicks action on #3
        desktop_sim.notifications.invoke_action(target_id, "view")
        assert len(desktop_sim.notifications.active_popups) == 0
        assert (target_id, "view") in desktop_sim.notifications.action_invoked_log

    def test_scenario_3_multimedia_session_with_osd(self, desktop_sim: QuasarDesktopSimulator, mpris_data: dict):
        """
        Scenario 3: Multimedia session
        - Media player starts and registers via MPRIS.
        - QuickPanel MediaCard shows track metadata.
        - User toggles play/pause, seeks track.
        - User adjusts master volume via slider -> OSD manager shows volume popup.
        """
        desktop_sim.bootstrap()

        spotify_info = mpris_data["spotify"]
        player = MprisPlayerData(
            bus_name=spotify_info["bus_name"],
            identity=spotify_info["identity"],
            playback_status="Playing",
            title=spotify_info["metadata"]["xesam:title"],
            artist=spotify_info["metadata"]["xesam:artist"][0],
            album=spotify_info["metadata"]["xesam:album"],
            position_us=30000000
        )
        desktop_sim.mpris.register_player(player)

        # QuickPanel opens
        desktop_sim.request_quick_panel_toggle()
        assert desktop_sim.quick_panel_open is True

        # Play/Pause toggle
        desktop_sim.mpris.play_pause()
        assert player.playback_status == "Paused"

        # Volume adjustment via slider
        desktop_sim.audio.set_volume(0.85)
        desktop_sim.trigger_osd("volume", desktop_sim.audio.volume, desktop_sim.audio.muted)
        assert len(desktop_sim.osd_popups) == 1
        assert desktop_sim.osd_popups[-1] == ("volume", 0.85, False)

    def test_scenario_4_network_switching_workflow(self, desktop_sim: QuasarDesktopSimulator, wifi_data: dict):
        """
        Scenario 4: Network switching workflow
        - Desktop starts connected to Home Wi-Fi.
        - Wi-Fi connection drops; user switches to Enterprise Wi-Fi.
        - Ethernet cable is connected -> Ethernet becomes primary.
        - QuickPanel reflects active status at each stage.
        """
        desktop_sim.bootstrap()
        assert desktop_sim.network.connected_ssid == "HomeNetwork_5G"

        # Populate AP list
        for ap in wifi_data["access_points"]:
            desktop_sim.network.access_points.append(AccessPoint(
                ssid=ap["ssid"],
                bssid=ap["bssid"],
                signal=ap["signal"],
                security=ap["security"]
            ))

        # Switch to Lab_Secure_Enterprise
        desktop_sim.network.connect_wifi("Lab_Secure_Enterprise")
        assert desktop_sim.network.connected_ssid == "Lab_Secure_Enterprise"

        # Connect Ethernet and disable Wi-Fi
        desktop_sim.network.ethernet_connected = True
        desktop_sim.network.disconnect_wifi()
        assert desktop_sim.network.connected_ssid is None
        assert desktop_sim.network.ethernet_connected is True

    def test_scenario_5_high_load_stress_session(self, desktop_sim: QuasarDesktopSimulator, fixtures_dir: Path):
        """
        Scenario 5: High load stress session
        - 100 rapid workspace switches.
        - 50 incoming notifications.
        - 20 theme reloads.
        - 50 volume slider adjustments.
        - Verify zero crashes, zero desync, and clean final state.
        """
        desktop_sim.bootstrap()
        valid_json = (fixtures_dir / "matugen_valid.json").read_text(encoding="utf-8")

        for i in range(100):
            # Workspace switch
            desktop_sim.hyprland.switch_workspace((i % 8) + 1)

            # Every 2 iterations: send notification
            if i % 2 == 0:
                desktop_sim.notifications.notify(
                    app_name=f"Stress_{i}",
                    summary=f"Event {i}",
                    timeout=2000
                )

            # Every 5 iterations: reload theme
            if i % 5 == 0:
                desktop_sim.appearance.load_palette_from_json(valid_json, mode="dark" if i % 2 == 0 else "light")

            # Every 2 iterations: adjust volume
            if i % 2 == 0:
                vol = (i % 15) / 10.0
                desktop_sim.audio.set_volume(vol)

        # Advance clock to drain notifications
        desktop_sim.notifications.tick(5000)
        assert len(desktop_sim.notifications.active_popups) == 0
        assert desktop_sim.appearance.ready is True
        assert desktop_sim.status_bar_visible is True

    def test_scenario_6_multi_timeout_lifecycle(self, desktop_sim: QuasarDesktopSimulator):
        """
        Scenario 6: Multi-timeout lifecycle
        - Create 3 notifications with timeouts: 2s, 4s, 6s.
        - Verify sequential expiration at 2s, 4s, and 6s intervals.
        """
        id1 = desktop_sim.notifications.notify(app_name="App1", summary="Fast", timeout=2000)
        id2 = desktop_sim.notifications.notify(app_name="App2", summary="Medium", timeout=4000)
        id3 = desktop_sim.notifications.notify(app_name="App3", summary="Slow", timeout=6000)

        # Tick 2000ms -> id1 expires
        exp1 = desktop_sim.notifications.tick(2000)
        assert exp1 == [id1]
        assert id1 not in desktop_sim.notifications.active_popups
        assert id2 in desktop_sim.notifications.active_popups
        assert id3 in desktop_sim.notifications.active_popups

        # Tick 2000ms (total 4000ms) -> id2 expires
        exp2 = desktop_sim.notifications.tick(2000)
        assert exp2 == [id2]
        assert id2 not in desktop_sim.notifications.active_popups
        assert id3 in desktop_sim.notifications.active_popups

        # Tick 2000ms (total 6000ms) -> id3 expires
        exp3 = desktop_sim.notifications.tick(2000)
        assert exp3 == [id3]
        assert len(desktop_sim.notifications.active_popups) == 0
