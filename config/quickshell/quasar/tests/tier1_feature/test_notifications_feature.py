"""
Tier 1 Feature Tests: Notifications Subsystem (Phase 2 / R1)
============================================================

Validates:
- DBus Notification daemon registration and invocation
- Toast UI visual structure and elements
- LayerShell overlay positioning and Region input mask click-through
- Per-card hover pause and resume timeout mechanics
- Action buttons dispatch and notification dismissal
"""

import json
from pathlib import Path
import pytest

from tests.test_harness import (
    MockNotificationDaemon,
    NotificationItem,
    QmlContractAnalyzer,
    get_project_root,
    verify_qmldir_entry,
)


class TestNotificationDaemonFeature:
    """Validates DBus org.freedesktop.Notifications daemon behavior and state."""

    def test_daemon_registration_and_simple_notify(self, mock_notifications: MockNotificationDaemon):
        """Feature 1.1: Verify notification creation with unique ID and default timeout."""
        notif_id = mock_notifications.notify(
            app_name="System",
            summary="Update Available",
            body="A new system update is ready to install.",
            timeout=5000
        )
        assert notif_id > 0
        assert notif_id in mock_notifications.active_popups
        item = mock_notifications.active_popups[notif_id]
        assert item.app_name == "System"
        assert item.summary == "Update Available"
        assert item.timeout_ms == 5000
        assert not item.paused

    def test_notification_replaces_id_semantics(self, mock_notifications: MockNotificationDaemon):
        """Feature 1.2: Verify updating existing notification using replaces_id."""
        initial_id = mock_notifications.notify(
            app_name="Downloader",
            summary="Downloading file...",
            body="Progress: 20%",
            timeout=10000
        )
        updated_id = mock_notifications.notify(
            app_name="Downloader",
            replaces_id=initial_id,
            summary="Downloading file...",
            body="Progress: 100%",
            timeout=3000
        )
        assert updated_id == initial_id
        assert len(mock_notifications.active_popups) == 1
        assert mock_notifications.active_popups[initial_id].body == "Progress: 100%"

    def test_notification_with_actions_and_invocation(self, mock_notifications: MockNotificationDaemon):
        """Feature 1.3: Verify interactive actions dispatch and trigger dismissal."""
        notif_id = mock_notifications.notify(
            app_name="MailClient",
            summary="New Email",
            body="Meeting at 3 PM",
            actions=["open", "Open Email", "archive", "Archive"],
            timeout=8000
        )
        assert notif_id in mock_notifications.active_popups
        item = mock_notifications.active_popups[notif_id]
        assert item.actions == ["open", "Open Email", "archive", "Archive"]

        # User clicks "open" action
        success = mock_notifications.invoke_action(notif_id, "open")
        assert success is True
        assert (notif_id, "open") in mock_notifications.action_invoked_log
        assert notif_id not in mock_notifications.active_popups  # dismissed on action

    def test_notification_per_card_hover_pause_resume(self, mock_notifications: MockNotificationDaemon):
        """Feature 1.4: Verify hovering pauses timeout countdown; exiting resumes it."""
        notif_id = mock_notifications.notify(
            app_name="Chat",
            summary="Alice",
            body="Are you free?",
            timeout=3000
        )

        # Time elapses 1000ms
        expired = mock_notifications.tick(1000)
        assert expired == []
        assert mock_notifications.active_popups[notif_id].remaining_ms == 2000

        # Mouse enters toast card -> pause
        mock_notifications.pause_timeout(notif_id)
        assert mock_notifications.active_popups[notif_id].paused is True

        # Time elapses 3000ms while paused -> must NOT expire
        expired = mock_notifications.tick(3000)
        assert expired == []
        assert mock_notifications.active_popups[notif_id].remaining_ms == 2000

        # Mouse exits toast card -> resume
        mock_notifications.resume_timeout(notif_id)
        assert mock_notifications.active_popups[notif_id].paused is False

        # Time elapses 2000ms -> expires
        expired = mock_notifications.tick(2000)
        assert notif_id in expired
        assert notif_id not in mock_notifications.active_popups

    def test_notification_manual_dismiss(self, mock_notifications: MockNotificationDaemon):
        """Feature 1.5: Verify user manual close with reason code 2 (DismissedByUser)."""
        notif_id = mock_notifications.notify(
            app_name="Music",
            summary="Now Playing",
            body="Artist - Song Title",
            timeout=0  # Persistent
        )
        assert notif_id in mock_notifications.active_popups
        closed = mock_notifications.close_notification(notif_id, reason=2)
        assert closed is True
        assert notif_id not in mock_notifications.active_popups
        assert (notif_id, 2) in mock_notifications.closed_log


class TestNotificationStaticContracts:
    """Validates QML static contracts and architectural constraints for Phase 2."""

    def test_notification_files_and_qmldir_contracts(self, project_root: Path):
        """Feature 1.6: Verify QML files and singleton registration in qmldir."""
        notif_dir = project_root / "notifications"
        services_dir = project_root / "services"

        notif_service_qml = services_dir / "NotificationService.qml"
        if notif_service_qml.exists():
            analyzer = QmlContractAnalyzer(notif_service_qml)
            assert analyzer.is_singleton(), "NotificationService must declare pragma Singleton"
            assert analyzer.has_signal("notificationAdded") or analyzer.has_signal("notified") or analyzer.has_function("notify") or analyzer.has_function("pauseTimeout")
            assert verify_qmldir_entry(services_dir / "qmldir", "NotificationService", "NotificationService.qml", is_singleton=True)

        notif_view_qml = notif_dir / "NotificationView.qml"
        if notif_view_qml.exists():
            analyzer = QmlContractAnalyzer(notif_view_qml)
            # Critical constraint R1: Hover detection must be in NotificationView.qml
            assert analyzer.has_hover_on_visual_card(), "NotificationView must attach hover to visual card with pauseTimeout/resumeTimeout"

        notifications_scope_qml = notif_dir / "Notifications.qml"
        if notifications_scope_qml.exists():
            analyzer = QmlContractAnalyzer(notifications_scope_qml)
            # Critical constraint R1: LayerShell overlay must use Region mask to prevent blocking clicks
            assert analyzer.has_region_mask(), "Notifications LayerShell scope must define Region mask for click-through"

    def test_notification_qmldir_registrations(self, project_root: Path):
        """Feature 1.7: Verify notifications/qmldir and services/qmldir registrations."""
        notif_dir = project_root / "notifications"
        services_dir = project_root / "services"

        assert verify_qmldir_entry(services_dir / "qmldir", "NotificationService", "NotificationService.qml", is_singleton=True)
        assert verify_qmldir_entry(notif_dir / "qmldir", "Notifications", "Notifications.qml", is_singleton=False)
        assert verify_qmldir_entry(notif_dir / "qmldir", "NotificationView", "NotificationView.qml", is_singleton=False)

    def test_shell_root_notification_integration(self, project_root: Path):
        """Feature 1.8: Verify ShellRoot.qml eager initialization and notifications IpcHandler."""
        shell_root_qml = project_root / "services" / "ShellRoot.qml"
        assert shell_root_qml.exists()
        content = shell_root_qml.read_text(encoding="utf-8")

        assert "NotificationService.init()" in content
        assert "Notifications" in content
        assert 'target: "notifications"' in content
        assert "dismiss" in content
        assert "pauseTimeout" in content
        assert "resumeTimeout" in content
        assert "invokeAction" in content

