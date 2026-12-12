import json
import os
from pathlib import Path
import subprocess
import sys

SCRIPT = Path(__file__).resolve().parents[1] / 'configure_local_model.py'


def test_first_run_and_existing_settings(tmp_path):
    env = dict(os.environ, HOME=str(tmp_path), XDG_STATE_HOME=str(tmp_path / 'state'))
    subprocess.run([sys.executable, str(SCRIPT), 'qwen2.5:1.5b'], env=env, check=True)
    root = tmp_path / 'state/chibi-pet'
    assert json.loads((root / 'selection.json').read_text())['selected_backend'] == 'direct'
    profile = json.loads((root / 'model_connection.json').read_text())
    assert profile['profiles'][profile['url']]['model'] == 'qwen2.5:1.5b'
    subprocess.run([sys.executable, str(SCRIPT), 'other'], env=env, check=True)
    assert json.loads((root / 'model_connection.json').read_text()) == profile
