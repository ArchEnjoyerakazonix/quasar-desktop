"""Start and stop only the screen recorder launched by this panel."""
import json
import os
from pathlib import Path
import signal
import subprocess
import sys
import time

PIDFILE = Path(os.environ.get('XDG_RUNTIME_DIR', '/tmp')) / f'quasar-recorder-{os.getuid()}.json'


def process_start(pid):
    try:
        text = Path(f'/proc/{pid}/stat').read_text()
        fields = text[text.rfind(')') + 2:].split()
        if fields[0] == 'Z': return None
        return fields[19]
    except (OSError, IndexError):
        return None


def active():
    try:
        data = json.loads(PIDFILE.read_text())
        pid = int(data['pid'])
        return pid if process_start(pid) == data['start'] and data['start'] is not None else None
    except (OSError, ValueError, KeyError, TypeError):
        return None


def run(action):
    pid = active()
    if action == 'status': return {'recording': pid is not None}
    if action == 'stop':
        if pid: os.kill(pid, signal.SIGINT)
        return {'recording': bool(pid)}
    if action != 'start': raise ValueError('Unknown recording action')
    if pid: return {'recording': True}
    videos = Path.home() / 'Videos'
    videos.mkdir(parents=True, exist_ok=True)
    output = videos / ('screen-' + time.strftime('%Y%m%d-%H%M%S') + '.mp4')
    proc = subprocess.Popen(['wf-recorder', '-f', str(output)], start_new_session=True,
                            stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    time.sleep(0.4)
    if proc.poll() is not None: raise RuntimeError('Screen recorder failed to start')
    start = process_start(proc.pid)
    if start is None: raise RuntimeError('Screen recorder exited during startup')
    temp = PIDFILE.with_suffix('.tmp')
    try:
        temp.write_text(json.dumps({'pid': proc.pid, 'start': start}))
        temp.replace(PIDFILE)
    except OSError:
        proc.send_signal(signal.SIGINT)
        raise
    return {'recording': True}


if __name__ == '__main__':
    try:
        print(json.dumps({'ok': True, **run(sys.argv[1])}))
    except Exception as exc:
        print(json.dumps({'ok': False, 'error': str(exc), 'recording': active() is not None}))
