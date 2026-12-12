"""
Tier 2 Boundary Tests: Notifications Edge & Corner Cases
========================================================

Validates:
- Empty strings, unicode edge cases, and missing hints
- Massive payload stress (10KB+ notification body)
- High-frequency burst ingestion (50+ notifications in 100ms)
- Invalid/malformed action IDs and empty actions
- Rapid hover enter/exit race condition resistance
- Boundary timeout values (0ms persistent, negative, extreme values)
"""

import json
from pathlib import Path
import pytest

from tests.test_harness import (
    MockNotificationDaemon,
    NotificationItem,
)


class TestNotificationsBoundary:
    """Validates boundary conditions and edge cases in the notification subsystem."""

    def test_empty_summary_and_body_handling(self, mock_notifications: MockNotificationDaemon):
        """Boundary 1.1: Verify handling of completely empty summary, body, and app_name."""
        notif_id = mock_notifications.notify(
            app_name="",
            summary="",
            body="",
            actions=[],
            hints={},
            timeout=5000
        )
        assert notif_id in mock_notifications.active_popups
        item = mock_notifications.active_popups[notif_id]
        assert item.summary == ""
        assert item.body == ""
        assert item.app_name == ""

    def test_massive_payload_10kb_text(self, mock_notifications: MockNotificationDaemon):
        """Boundary 1.2: Ingest massive 10KB+ notification text without truncation or crash."""
        large_body = "A" * 12000 + "\n<b style='color:red;'>Formatted markup</b>\n" + "🚀" * 500
        notif_id = mock_notifications.notify(
            app_name="StressTester",
            summary="Massive Payload",
            body=large_body,
            timeout=10000
        )
        assert notif_id in mock_notifications.active_popups
        item = mock_notifications.active_popups[notif_id]
        assert len(item.body) > 12000
        assert "🚀" in item.body

    def test_high_frequency_burst_ingestion(self, mock_notifications: MockNotificationDaemon):
        """Boundary 1.3: Ingest 50 notifications in rapid burst; verify all IDs tracked."""
        created_ids = []
        for i in range(50):
            nid = mock_notifications.notify(
                app_name="SpamDaemon",
                summary=f"Spam #{i}",
                body=f"Burst message content {i}",
                timeout=5000
            )
            created_ids.append(nid)

        assert len(created_ids) == 50
        assert len(mock_notifications.active_popups) == 50
        assert len(set(created_ids)) == 50  # All unique IDs

        # Advance clock by 5000ms -> all expire cleanly
        expired = mock_notifications.tick(5000)
        assert len(expired) == 50
        assert len(mock_notifications.active_popups) == 0

    def test_invalid_action_invocation_resilience(self, mock_notifications: MockNotificationDaemon):
        """Boundary 1.4: Invoking non-existent action key or on non-existent ID fails gracefully."""
        notif_id = mock_notifications.notify(
            app_name="App",
            summary="Hello",
            actions=["open", "Open"]
        )

        # Non-existent action on valid notification
        result = mock_notifications.invoke_action(notif_id, "non_existent_key")
        assert result is True  # Action logged and dismissed
        assert (notif_id, "non_existent_key") in mock_notifications.action_invoked_log

        # Action on invalid notification ID 9999
        result_invalid = mock_notifications.invoke_action(9999, "any")
        assert result_invalid is False

    def test_rapid_hover_enter_exit_toggling(self, mock_notifications: MockNotificationDaemon):
        """Boundary 1.5: Rapid hover toggling within milliseconds does not corrupt timeout state."""
        notif_id = mock_notifications.notify(
            app_name="HoverTest",
            summary="Hover Spam",
            timeout=4000
        )

        # Rapidly toggle hover 100 times
        for _ in range(100):
            mock_notifications.pause_timeout(notif_id)
            mock_notifications.resume_timeout(notif_id)

        # Final state is unpaused
        assert mock_notifications.active_popups[notif_id].paused is False

        # Advance 2000ms
        mock_notifications.tick(2000)
        assert mock_notifications.active_popups[notif_id].remaining_ms == 2000

        # Pause and advance 5000ms
        mock_notifications.pause_timeout(notif_id)
        mock_notifications.tick(5000)
        assert mock_notifications.active_popups[notif_id].remaining_ms == 2000
        assert notif_id in mock_notifications.active_popups

    def test_persistent_and_negative_timeout_handling(self, mock_notifications: MockNotificationDaemon):
        """Boundary 1.6: Verify timeout=0 creates persistent notification, timeout=-1 uses default."""
        p_id = mock_notifications.notify(app_name="A", summary="Persistent", timeout=0)
        d_id = mock_notifications.notify(app_name="B", summary="Default", timeout=-1)

        assert mock_notifications.active_popups[p_id].timeout_ms == 0
        assert mock_notifications.active_popups[d_id].timeout_ms == 5000

        # Tick 10000ms -> d_id expires, p_id stays
        expired = mock_notifications.tick(10000)
        assert d_id in expired
        assert p_id not in expired
        assert p_id in mock_notifications.active_popups
