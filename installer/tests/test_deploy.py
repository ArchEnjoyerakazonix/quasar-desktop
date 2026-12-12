import json
import os
import subprocess
import sys
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / 'deploy.py'
COMPONENTS = ['.config/hypr', '.config/quickshell/quasar',
              '.config/quickshell/chibi-pet', '.local/share/quasar']

def prepare(tmp_path):
    stage, home = tmp_path / 'stage', tmp_path / 'home'
    stage.mkdir(); home.mkdir()
    for rel in COMPONENTS:
        p = stage / rel
        p.mkdir(parents=True)
        (p / 'new').write_text(rel)
    p = stage / '.local/bin/quasar'
    p.parent.mkdir(parents=True)
    p.write_text('new binary')
    return stage, home

def test_backup_and_preserve_unrelated(tmp_path):
    stage, home = prepare(tmp_path)
    old = home / '.config/hypr'
    old.mkdir(parents=True)
    (old / 'old').write_text('original')
    other = home / '.local/bin/other'
    other.parent.mkdir(parents=True)
    other.write_text('untouched')
    res = subprocess.run([sys.executable, str(SCRIPT), str(stage), str(home)], capture_output=True, text=True, check=True)
    backup = Path(res.stdout.split('Backup: ', 1)[1].strip())
    assert (backup / '.config/hypr/old').read_text() == 'original'
    assert (home / '.config/hypr/new').exists()
    assert not (home / '.config/hypr/old').exists()
    assert other.read_text() == 'untouched'
    assert json.loads((backup / 'manifest.json').read_text())['target_home'] == str(home)

def test_refuses_symlinked_parent(tmp_path):
    stage, home = prepare(tmp_path)
    outside = tmp_path / 'outside'; outside.mkdir()
    (home / '.config').symlink_to(outside, target_is_directory=True)
    result = subprocess.run([sys.executable, str(SCRIPT), str(stage), str(home)], capture_output=True, text=True)
    assert result.returncode != 0
    assert 'symlinked parent' in result.stderr
    assert not list(outside.iterdir())

def test_failed_copy_rolls_back(tmp_path):
    stage, home = prepare(tmp_path)
    old = home / '.config/hypr'; old.mkdir(parents=True)
    (old / 'old').write_text('original')
    # Make the second component impossible to copy after backup; deployment
    # must restore earlier directories rather than leave a half-installed set.
    fault_script = '''
import os, runpy, shutil, sys
real = shutil.copytree
calls = 0
def fault(*args, **kwargs):
 global calls
 calls += 1
 if calls == 2: raise OSError('simulated failure')
 return real(*args, **kwargs)
shutil.copytree = fault
sys.argv = [sys.argv[1], sys.argv[2], sys.argv[3]]
runpy.run_path(sys.argv[0], run_name='__main__')
'''
    result = subprocess.run([sys.executable, '-c', fault_script, str(SCRIPT), str(stage), str(home)], capture_output=True, text=True)
    assert result.returncode != 0
    assert (home / '.config/hypr/old').read_text() == 'original'
    assert not (home / '.config/hypr/new').exists()

def test_bundled_avatars_preserve_existing(tmp_path):
    stage, home = prepare(tmp_path)
    avatars = stage / '.local/state/chibi-pet/avatars'
    for name in ('existing', 'new'):
        p = avatars / name; p.mkdir(parents=True)
        (p / 'avatar.json').write_text('shipped')
    old = home / '.local/state/chibi-pet/avatars/existing'
    old.mkdir(parents=True)
    (old / 'avatar.json').write_text('customised')
    subprocess.run([sys.executable, str(SCRIPT), str(stage), str(home)], capture_output=True, text=True, check=True)
    assert (old / 'avatar.json').read_text() == 'customised'
    assert (home / '.local/state/chibi-pet/avatars/new/avatar.json').read_text() == 'shipped'
