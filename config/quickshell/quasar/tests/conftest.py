"""
Pytest configuration and shared fixtures for Quickshell Quasar E2E test suite.
"""

import json
from pathlib import Path
import pytest

from tests.test_harness import (
    QuasarDesktopSimulator,
    MockAppearanceService,
    MockAudioService,
    MockBluetoothService,
    MockHyprlandIPC,
    MockMprisService,
    MockNetworkService,
    MockNotificationDaemon,
    ProcessHelperRuntime,
    get_fixtures_dir,
    get_project_root,
)


@pytest.fixture(scope="session")
def project_root() -> Path:
    return get_project_root()


@pytest.fixture(scope="session")
def fixtures_dir() -> Path:
    return get_fixtures_dir()


@pytest.fixture
def desktop_sim() -> QuasarDesktopSimulator:
    sim = QuasarDesktopSimulator()
    return sim


@pytest.fixture
def mock_notifications() -> MockNotificationDaemon:
    return MockNotificationDaemon()


@pytest.fixture
def mock_appearance() -> MockAppearanceService:
    return MockAppearanceService()


@pytest.fixture
def mock_audio() -> MockAudioService:
    return MockAudioService()


@pytest.fixture
def mock_mpris() -> MockMprisService:
    return MockMprisService()


@pytest.fixture
def mock_network() -> MockNetworkService:
    return MockNetworkService()


@pytest.fixture
def mock_bluetooth() -> MockBluetoothService:
    return MockBluetoothService()


@pytest.fixture
def mock_hyprland() -> MockHyprlandIPC:
    return MockHyprlandIPC()


@pytest.fixture
def process_helper() -> type[ProcessHelperRuntime]:
    return ProcessHelperRuntime


@pytest.fixture(scope="session")
def matugen_valid_data(fixtures_dir: Path) -> dict:
    p = fixtures_dir / "matugen_valid.json"
    return json.loads(p.read_text(encoding="utf-8"))


@pytest.fixture(scope="session")
def notification_payloads(fixtures_dir: Path) -> dict:
    p = fixtures_dir / "notification_payloads.json"
    return json.loads(p.read_text(encoding="utf-8"))


@pytest.fixture(scope="session")
def mpris_data(fixtures_dir: Path) -> dict:
    p = fixtures_dir / "mpris_metadata.json"
    return json.loads(p.read_text(encoding="utf-8"))


@pytest.fixture(scope="session")
def wifi_data(fixtures_dir: Path) -> dict:
    p = fixtures_dir / "wifi_scan_data.json"
    return json.loads(p.read_text(encoding="utf-8"))


@pytest.fixture(scope="session")
def bluetooth_data(fixtures_dir: Path) -> dict:
    p = fixtures_dir / "bluetooth_devices.json"
    return json.loads(p.read_text(encoding="utf-8"))
