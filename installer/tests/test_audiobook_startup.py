import importlib.util
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys

import pytest


ROOT = Path(__file__).resolve().parents[2]
CLI = ROOT / 'data/quasar/bookd/cli.py'


@pytest.mark.skipif(not shutil.which('dbus-run-session') or importlib.util.find_spec('dbus') is None,
                    reason='requires an isolated D-Bus session and python-dbus')
def test_passive_status_does_not_start_an_unconfigured_player(tmp_path):
    env = dict(os.environ, HOME=str(tmp_path), XDG_STATE_HOME=str(tmp_path / 'state'),
               XDG_DATA_HOME=str(tmp_path / 'data'), XDG_CACHE_HOME=str(tmp_path / 'cache'),
               PYTHONDONTWRITEBYTECODE='1')
    result = subprocess.run(['dbus-run-session', '--', sys.executable, str(CLI), 'json-status'],
                            env=env, text=True, capture_output=True, timeout=15, check=True)
    assert json.loads(result.stdout) == {}
    assert not (tmp_path / '.local/state/bookd/daemon.pid').exists()
