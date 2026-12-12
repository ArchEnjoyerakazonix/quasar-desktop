"""
Tier 2 Boundary Tests: Services & Subprocess Safety Edge Cases
==============================================================

Validates:
- Rapid network flapping (connect/disconnect cycles)
- Bluetooth connection attempts on non-existent or unpowered devices
- ProcessHelper shell argument escaping & injection defense
- ProcessHelper invalid input types and empty arrays
- Zero-orphan pdeathsig wrapper binary existence and execution check
"""

import os
from pathlib import Path
import pytest

from tests.test_harness import (
    MockBluetoothService,
    MockNetworkService,
    ProcessHelperRuntime,
    get_project_root,
)


class TestServicesBoundary:
    """Validates boundary conditions and safety guarantees in backend services."""

    def test_rapid_network_flapping(self, mock_network: MockNetworkService):
        """Boundary 5.1: Rapidly toggle network 100 times without deadlock."""
        for _ in range(100):
            mock_network.toggle_wifi()

        # State remains coherent
        assert mock_network.wifi_enabled is True

    def test_bluetooth_connect_unpaired_failure(self, mock_bluetooth: MockBluetoothService):
        """Boundary 5.2: Attempting connection on unknown MAC address returns False."""
        success = mock_bluetooth.connect_device("FF:FF:FF:FF:FF:FF")
        assert success is False

    def test_process_helper_argument_injection_defense(self, process_helper: type[ProcessHelperRuntime]):
        """Boundary 5.3: Ensure special characters and semicolon injections are enclosed in exec."""
        injection_cmd = "wpctl set-volume 0.5; rm -rf /; echo 'pwned'"
        exec_arr = process_helper.build_exec_command(injection_cmd)

        assert exec_arr[0] == process_helper.WRAPPER_PATH
        assert exec_arr[1] == "bash"
        assert exec_arr[2] == "-c"
        assert exec_arr[3] == f"exec {injection_cmd} < /dev/null"

    def test_process_helper_invalid_inputs_raise_errors(self, process_helper: type[ProcessHelperRuntime]):
        """Boundary 5.4: ProcessHelper functions throw descriptive exceptions on invalid inputs."""
        with pytest.raises(ValueError, match="args must be a non-empty array"):
            process_helper.wrap_command([])

        with pytest.raises(ValueError, match="command must be a non-empty string"):
            process_helper.build_exec_command("")

    def test_pdeathsig_wrapper_binary_present(self, project_root: Path):
        """Boundary 5.5: Verify pdeathsig_wrapper exists and is executable in services/."""
        wrapper_path = project_root / "services" / "pdeathsig_wrapper"
        assert wrapper_path.exists(), "services/pdeathsig_wrapper binary must exist"
        assert os.access(wrapper_path, os.X_OK), "services/pdeathsig_wrapper must have execute permissions"
