from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]


def test_lock_ipc_has_no_passwordless_unlock():
    shell = (ROOT / 'config/quickshell/quasar/services/ShellRoot.qml').read_text()
    lock_ipc = shell.split('target: "lock"', 1)[1].split('target:', 1)[0]
    assert 'function unlock(' not in lock_ipc
    assert 'LockscreenService.unlock()' not in lock_ipc
    service = (ROOT / 'config/quickshell/quasar/services/LockscreenService.qml').read_text()
    toggle = service.split('function toggle(): void {', 1)[1].split('\n    }', 1)[0]
    assert 'root.unlock(' not in toggle
