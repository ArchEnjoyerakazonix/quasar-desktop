import os
from pathlib import Path
import subprocess
import importlib.util

ROOT = Path(__file__).resolve().parents[2]
RESTORE = ROOT / 'config/hypr/wallpaper-daemon/restore.sh'
SET = ROOT / 'config/hypr/wallpaper-daemon/set-wallpaper.sh'
CONTROLLER = ROOT / 'config/hypr/wallpaper-daemon/workspace_wallpaper.py'


def executable(path, text):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text('#!/bin/bash\n' + text + '\n')
    path.chmod(0o755)


def test_restore_selected_or_default(tmp_path):
    home = tmp_path / 'home'
    default = home / '.local/share/quasar/default-wallpaper.png'
    default.parent.mkdir(parents=True)
    default.write_bytes(b'image')
    bins = tmp_path / 'bin'
    log = tmp_path / 'calls'
    executable(bins / 'pgrep', 'exit 1')
    executable(bins / 'awww-daemon', 'exit 0')
    executable(bins / 'awww', 'if [ "$1" = img ]; then printf "%s\\n" "${@: -1}" >> "$LOG"; fi')
    env = dict(os.environ, HOME=str(home), XDG_STATE_HOME=str(home / '.local/state'),
               PATH=str(bins) + ':' + os.environ['PATH'], LOG=str(log))
    subprocess.run(['bash', str(RESTORE)], env=env, check=True)
    assert log.read_text().strip() == str(default)
    selected = home / 'selected image.png'
    selected.write_bytes(b'image')
    state = home / '.local/state/quasar/wallpaper'
    state.parent.mkdir(parents=True)
    state.write_text(str(selected) + '\n')
    subprocess.run(['bash', str(RESTORE)], env=env, check=True)
    assert log.read_text().splitlines()[-1] == str(selected)


def test_per_workspace_per_monitor_and_legacy(tmp_path, monkeypatch):
    spec = importlib.util.spec_from_file_location('workspace_wallpaper', CONTROLLER)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    home = tmp_path / 'home'
    home.mkdir()
    monkeypatch.setattr(module, 'HOME', home)
    monkeypatch.setattr(module, 'STATE', home / '.local/state/quasar')
    monkeypatch.setattr(module, 'RUNTIME', tmp_path / 'runtime')
    monkeypatch.setattr(module, 'LEGACY', home / '.config/hypr/wallpaper-daemon/config')
    first = home / 'one | &.png'; first.write_bytes(b'image')
    second = home / 'two.png'; second.write_bytes(b'image')
    legacy = home / 'legacy.png'; legacy.write_bytes(b'image')
    old = module.LEGACY / 'virtual-2/defaults.conf'
    old.parent.mkdir(parents=True)
    old.write_text(f'w-3={legacy}\n')
    current = [{'name': 'virtual-1', 'activeWorkspace': {'id': 1, 'name': '1'}},
               {'name': 'virtual-2', 'activeWorkspace': {'id': 3, 'name': '3'}}]
    calls = []
    monkeypatch.setattr(module, 'monitors', lambda: current)
    monkeypatch.setattr(module, 'apply', lambda monitor, path: calls.append((monitor, path)))
    module.save('1', 'virtual-1', str(first))
    module.save('2', 'virtual-1', str(second))
    assert ('virtual-1', str(first)) in calls
    assert ('virtual-2', str(legacy)) in calls
    assert ('virtual-1', str(second)) not in calls  # inactive workspace
    calls.clear()
    current[0]['activeWorkspace'] = {'id': 2, 'name': '2'}
    module.sync()
    assert ('virtual-1', str(second)) in calls
    assert ('virtual-2', str(legacy)) in calls
    module.save('name:notes', 'virtual-1', str(first))
    current[0]['activeWorkspace'] = {'id': -1337, 'name': 'notes'}
    calls.clear(); module.sync()
    assert ('virtual-1', str(first)) in calls


def test_restore_video_uses_video_backend(tmp_path):
    home = tmp_path / 'home'
    video = home / 'saved.webm'
    video.parent.mkdir()
    video.write_bytes(b'video')
    state = home / '.local/state/quasar/wallpaper'
    state.parent.mkdir(parents=True)
    state.write_text(str(video) + '\n')
    log = tmp_path / 'video-call'
    executable(home / '.config/hypr/wallpaper-daemon/mpvpaper.sh', 'printf "%s\\n" "$@" > "$LOG"')
    bins = tmp_path / 'bin'
    executable(bins / 'pgrep', 'exit 1')
    executable(bins / 'mpvpaper', 'exit 0')
    env = dict(os.environ, HOME=str(home), XDG_STATE_HOME=str(home / '.local/state'),
               PATH=str(bins) + ':' + os.environ['PATH'], LOG=str(log))
    subprocess.run(['bash', str(RESTORE)], env=env, check=True)
    assert log.read_text().splitlines() == ['ALL', str(video)]
