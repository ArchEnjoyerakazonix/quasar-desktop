#!/usr/bin/env python3
"""Per-output Hyprland workspace wallpapers, driven by socket2 events."""
import argparse
import fcntl
import hashlib
import json
import os
from pathlib import Path
import select
import signal
import socket
import subprocess
import sys
import tempfile
import time

HOME = Path.home()
STATE = Path(os.environ.get('XDG_STATE_HOME', HOME / '.local/state')) / 'quasar'
RUNTIME = Path(os.environ.get('XDG_RUNTIME_DIR', '/tmp')) / 'quasar-workspace-wallpapers'
LEGACY = HOME / '.config/hypr/wallpaper-daemon/config'
VIDEO = {'.mp4', '.webm', '.mkv', '.avi', '.mov', '.m4v'}


def atomic_write(path, content):
    path.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile('w', encoding='utf-8', dir=path.parent, delete=False) as stream:
        tmp = Path(stream.name)
        try:
            stream.write(content)
        except BaseException:
            tmp.unlink(missing_ok=True)
            raise
    try:
        tmp.replace(path)
    finally:
        tmp.unlink(missing_ok=True)


def read_json(path):
    try:
        value = json.loads(path.read_text(encoding='utf-8'))
        return value if isinstance(value, dict) else {}
    except (OSError, ValueError):
        return {}


def monitors():
    result = subprocess.run(['hyprctl', 'monitors', '-j'], capture_output=True, text=True, timeout=5, check=True)
    value = json.loads(result.stdout)
    if not isinstance(value, list):
        raise ValueError('Invalid monitor list')
    return value


def valid_monitor(name):
    return isinstance(name, str) and name not in ('', '.', '..') and '/' not in name and '\n' not in name and '\x00' not in name


def workspace_key(workspace):
    identifier, name = workspace.get('id'), workspace.get('name', '')
    if isinstance(identifier, int) and identifier > 0:
        return str(identifier)
    if isinstance(name, str) and name and not name.startswith('special:') and '\n' not in name:
        return 'name:' + name
    return ''


def select_wallpaper(data, monitor, workspace):
    by_monitor = data.get(monitor, {})
    if isinstance(by_monitor, dict):
        path = by_monitor.get(str(workspace), '')
        if isinstance(path, str) and Path(path).is_file():
            return path
    # Read old per-workspace settings without rewriting the user's existing file.
    try:
        for line in (LEGACY / monitor / 'defaults.conf').read_text(encoding='utf-8').splitlines():
            key, sep, value = line.partition('=')
            if sep and key == f'w-{workspace}' and Path(value).is_file():
                return value
    except OSError:
        pass
    for path in (STATE / 'wallpaper', LEGACY / 'current.conf'):
        try:
            value = path.read_text(encoding='utf-8').splitlines()[0]
            if Path(value).is_file():
                return value
        except (OSError, IndexError):
            pass
    default = HOME / '.local/share/quasar/default-wallpaper.png'
    return str(default) if default.is_file() else ''


def pid_file(monitor):
    return RUNTIME / ('video-' + hashlib.sha256(monitor.encode()).hexdigest()[:20] + '.json')


def managed_video(monitor):
    info = read_json(pid_file(monitor))
    try:
        pid = int(info['pid'])
        if pid <= 1 or Path(f'/proc/{pid}').stat().st_uid != os.getuid():
            return None
        stat = Path(f'/proc/{pid}/stat').read_text().rsplit(')', 1)[1].split()
        args = Path(f'/proc/{pid}/cmdline').read_bytes().split(b'\0')
        if stat[0] == 'Z' or stat[19] != str(info['start']) or Path(os.fsdecode(args[0])).name != 'mpvpaper':
            return None
        if os.fsencode(monitor) not in args or os.fsencode(info['path']) not in args:
            return None
        return info
    except (OSError, ValueError, KeyError, IndexError, TypeError):
        return None


def stop_video(monitor):
    info = managed_video(monitor)
    if info:
        try:
            os.kill(int(info['pid']), signal.SIGTERM)
        except ProcessLookupError:
            pass
    pid_file(monitor).unlink(missing_ok=True)


def ensure_awww():
    def ready():
        return subprocess.run(['awww', 'query'], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=3).returncode == 0
    if ready():
        return
    subprocess.Popen(['awww-daemon', '--no-cache'], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                     stderr=subprocess.DEVNULL, start_new_session=True)
    for _ in range(100):
        time.sleep(.1)
        if ready():
            return
    raise RuntimeError('Wallpaper daemon did not become ready')


def apply(monitor, path):
    RUNTIME.mkdir(mode=0o700, parents=True, exist_ok=True)
    if Path(path).suffix.lower() in VIDEO:
        current = managed_video(monitor)
        if current and current.get('path') == path:
            return
        stop_video(monitor)
        proc = subprocess.Popen(['mpvpaper', '-p', '-a', 'FULL', '-o', 'no-audio loop hwdec=auto', monitor, path],
                                stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                                start_new_session=True)
        time.sleep(.5)
        if proc.poll() is not None:
            raise RuntimeError(f'Video wallpaper failed on {monitor}')
        stat = Path(f'/proc/{proc.pid}/stat').read_text().rsplit(')', 1)[1].split()
        atomic_write(pid_file(monitor), json.dumps({'pid': proc.pid, 'start': stat[19], 'path': path}))
    else:
        stop_video(monitor)
        ensure_awww()
        query = subprocess.run(['awww', 'query'], capture_output=True, text=True, timeout=3, check=True).stdout
        if any(line.startswith(f': {monitor}:') and line.endswith('image: ' + path) for line in query.splitlines()):
            return
        for attempt in range(30):
            result = subprocess.run(['awww', 'img', '--transition-type', 'none', '--outputs', monitor, path],
                                    stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=15)
            if result.returncode == 0:
                return
            time.sleep(.1)
        raise RuntimeError(f'Could not apply wallpaper on {monitor}')


def sync():
    RUNTIME.mkdir(mode=0o700, parents=True, exist_ok=True)
    with (RUNTIME / 'apply.lock').open('w') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        data = read_json(STATE / 'workspace-wallpapers.json')
        errors = []
        for monitor in monitors():
            name = monitor.get('name')
            workspace = workspace_key(monitor.get('activeWorkspace', {}))
            if not valid_monitor(name) or not workspace:
                continue
            path = select_wallpaper(data, name, workspace)
            if path:
                try:
                    apply(name, path)
                except (OSError, ValueError, subprocess.SubprocessError, RuntimeError) as exc:
                    errors.append(f'Wallpaper on {name}: {exc}')
        if errors:
            raise RuntimeError('; '.join(errors))


def save(workspace, monitor, path):
    numeric = workspace.isdecimal() and int(workspace) > 0
    named = workspace.startswith('name:') and len(workspace) > 5 and '\n' not in workspace and '\x00' not in workspace
    if not valid_monitor(monitor) or not (numeric or named):
        raise ValueError('Invalid monitor or workspace')
    if '\n' in path or not Path(path).is_file():
        raise ValueError('Wallpaper file is unavailable')
    path = str(Path(path).resolve())
    STATE.mkdir(mode=0o700, parents=True, exist_ok=True)
    with (STATE / 'workspace-wallpapers.lock').open('w') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        state_path = STATE / 'workspace-wallpapers.json'
        data = read_json(state_path)
        if not isinstance(data.get(monitor), dict):
            data[monitor] = {}
        data[monitor][str(int(workspace)) if numeric else workspace] = path
        atomic_write(state_path, json.dumps(data, ensure_ascii=False, indent=2) + '\n')
    sync()


def watch():
    RUNTIME.mkdir(mode=0o700, parents=True, exist_ok=True)
    with (RUNTIME / 'watch.lock').open('w') as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            return
        while True:
            try:
                sync()
                signature = os.environ['HYPRLAND_INSTANCE_SIGNATURE']
                socket_path = Path(os.environ['XDG_RUNTIME_DIR']) / 'hypr' / signature / '.socket2.sock'
                with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as sock:
                    sock.connect(str(socket_path))
                    pending = b''
                    while True:
                        ready, _, _ = select.select([sock], [], [], 15)
                        if ready:
                            data = sock.recv(65536)
                            if not data:
                                break
                            pending += data
                            lines = pending.split(b'\n')
                            pending = lines.pop()[-65536:]
                            events = ('workspace', 'focusedmon', 'moveworkspace', 'monitoradded',
                                      'monitorremoved', 'configreloaded')
                            if not any(line.decode(errors='replace').startswith(events) for line in lines):
                                continue
                        sync()
            except (OSError, KeyError, ValueError, RuntimeError, subprocess.SubprocessError) as exc:
                print(f'Wallpaper watcher: {exc}', file=sys.stderr, flush=True)
                time.sleep(3)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest='action', required=True)
    sub.add_parser('watch')
    sub.add_parser('sync')
    setter = sub.add_parser('set')
    setter.add_argument('workspace')
    setter.add_argument('monitor')
    setter.add_argument('path')
    args = parser.parse_args()
    if args.action == 'set':
        save(args.workspace, args.monitor, args.path)
    elif args.action == 'sync':
        sync()
    else:
        watch()


if __name__ == '__main__':
    try:
        main()
    except (OSError, ValueError, subprocess.SubprocessError, RuntimeError) as error:
        print(f'Wallpaper: {error}', file=sys.stderr)
        raise SystemExit(1)
