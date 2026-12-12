import json
import os
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[2]
DEPLOY = ROOT / 'installer/deploy.py'
RESTORE = ROOT / 'local/bin/quasar-restore'
CHECK = ROOT / 'local/bin/quasar-check'
COMPONENTS = ('.config/hypr', '.config/quickshell/quasar',
              '.config/quickshell/chibi-pet', '.local/share/quasar')


def prepare(tmp_path):
    home, stage = tmp_path / 'home', tmp_path / 'stage'
    home.mkdir(); stage.mkdir()
    for rel in COMPONENTS:
        directory = stage / rel
        directory.mkdir(parents=True)
        (directory / 'new').write_text('new')
    old = home / '.config/hypr'
    old.mkdir(parents=True)
    (old / 'old').write_text('previous')
    result = subprocess.run([sys.executable, str(DEPLOY), str(stage), str(home)],
                            check=True, text=True, capture_output=True)
    backup = Path(result.stdout.split('Backup: ', 1)[1].strip())
    return home, backup


def invoke(home, *args, **kwargs):
    return subprocess.run([sys.executable, str(RESTORE), *args], env=dict(os.environ, HOME=str(home)),
                          capture_output=True, text=True, **kwargs)


def test_preview_restore_and_undo_preserve_new_changes(tmp_path):
    home, backup = prepare(tmp_path)
    current = home / '.config/hypr/new'
    current.write_text('changed after install')
    preview = invoke(home, '--restore', backup.name, '--dry-run', check=True)
    assert 'restore previous' in preview.stdout and current.read_text() == 'changed after install'
    assert backup.name in invoke(home, '--list', check=True).stdout
    result = invoke(home, '--restore', backup.name, '--yes', check=True)
    safety = Path(result.stdout.split('Current versions saved in: ', 1)[1].splitlines()[0])
    assert (home / '.config/hypr/old').read_text() == 'previous'
    assert (backup / '.config/hypr/old').read_text() == 'previous'
    assert (safety / '.config/hypr/new').read_text() == 'changed after install'
    invoke(home, '--restore', safety.name, '--yes', check=True)
    assert current.read_text() == 'changed after install'


def test_unified_entry_previews_and_restores_backup(tmp_path):
    home, backup = prepare(tmp_path)
    entry = ROOT / 'install.sh'
    env = dict(os.environ, HOME=str(home))
    preview = subprocess.run([str(entry), '--restore', backup.name, '--dry-run'],
                             env=env, text=True, capture_output=True, check=True)
    assert 'restore previous' in preview.stdout
    assert (home / '.config/hypr/new').read_text() == 'new'
    subprocess.run([str(entry), '--restore', backup.name, '--yes'],
                   env=env, text=True, capture_output=True, check=True)
    assert (home / '.config/hypr/old').read_text() == 'previous'


def test_rejects_malicious_manifest_before_modifying_anything(tmp_path):
    home, backup = prepare(tmp_path)
    manifest = json.loads((backup / 'manifest.json').read_text())
    manifest['entries'].append({'path': '../outside', 'previously_existed': False})
    (backup / 'manifest.json').write_text(json.dumps(manifest))
    outside = tmp_path / 'outside'; outside.write_text('safe')
    result = invoke(home, '--restore', backup.name, '--yes')
    assert result.returncode != 0 and outside.read_text() == 'safe'
    assert (home / '.config/hypr/new').read_text() == 'new'


def test_rejects_missing_content_and_symlink_parent(tmp_path):
    home, backup = prepare(tmp_path)
    (backup / '.config/hypr/old').unlink()
    (backup / '.config/hypr').rmdir()
    assert invoke(home, '--restore', backup.name, '--yes').returncode != 0
    assert (home / '.config/hypr/new').read_text() == 'new'
    (backup / '.config/hypr').mkdir()
    (backup / '.config/hypr/old').write_text('previous')
    (home / '.config/hypr/new').unlink()
    (home / '.config/hypr').rmdir()
    (home / '.config/quickshell/quasar/new').unlink()
    (home / '.config/quickshell/quasar').rmdir()
    (home / '.config/quickshell').rename(home / '.config/elsewhere')
    (home / '.config/quickshell').symlink_to(tmp_path, target_is_directory=True)
    assert invoke(home, '--restore', backup.name, '--yes').returncode != 0


def test_failed_restore_rolls_back_current_files(tmp_path):
    home, backup = prepare(tmp_path)
    current = home / '.config/hypr/new'
    current.write_text('do not lose this')
    fault = '''
import runpy, shutil, sys
def fail(*args, **kwargs): raise OSError('simulated copy failure')
shutil.copytree = fail
sys.argv = [sys.argv[1], '--restore', sys.argv[2], '--yes']
runpy.run_path(sys.argv[0], run_name='__main__')
'''
    result = subprocess.run([sys.executable, '-c', fault, str(RESTORE), backup.name],
                            env=dict(os.environ, HOME=str(home)), capture_output=True, text=True)
    assert result.returncode != 0
    assert current.read_text() == 'do not lose this'
    assert (backup / '.config/hypr/old').read_text() == 'previous'


def test_first_login_notifies_once_only_after_success(tmp_path):
    home = tmp_path / 'home'; home.mkdir()
    bins = tmp_path / 'bin'; bins.mkdir()
    log = tmp_path / 'calls'
    notify = bins / 'notify-send'
    notify.write_text('#!/bin/sh\nprintf "called\\n" >> "$LOG"\nexit "${FAIL:-0}"\n')
    notify.chmod(0o755)
    env = dict(os.environ, HOME=str(home), PATH=str(bins) + ':' + os.environ['PATH'],
               LOG=str(log), QUASAR_WELCOME_RETRIES='1')
    subprocess.run([sys.executable, str(CHECK), '--notify-once'], env=env | {'FAIL': '1'}, check=True)
    marker = home / '.local/state/quasar-installer/first-login-v1'
    assert not marker.exists()
    subprocess.run([sys.executable, str(CHECK), '--notify-once'], env=env, check=True)
    subprocess.run([sys.executable, str(CHECK), '--notify-once'], env=env, check=True)
    assert marker.exists() and log.read_text().splitlines() == ['called', 'called']
    status = subprocess.run([sys.executable, str(CHECK)], env=env, capture_output=True, text=True, check=True)
    assert 'Recovery:' in status.stdout and 'Voice:' in status.stdout


def test_first_run_status_does_not_expose_credentials(tmp_path):
    home = tmp_path / 'home'; home.mkdir()
    state = home / '.local/state/chibi-pet'; state.mkdir(parents=True)
    (state / 'selection.json').write_text(json.dumps({'selected_backend': 'direct'}))
    url = 'https://example.test/v1'
    (state / 'model_connection.json').write_text(json.dumps({
        'url': url, 'profiles': {url: {'model': 'example-model', 'key': 'secret-test-value'}}}))
    result = subprocess.run([sys.executable, str(CHECK)], env=dict(os.environ, HOME=str(home)),
                            capture_output=True, text=True, check=True)
    assert 'example-model' in result.stdout and 'not tested' in result.stdout
    assert 'secret-test-value' not in result.stdout + result.stderr
