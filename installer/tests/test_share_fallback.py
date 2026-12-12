import importlib.machinery
import importlib.util
import os
from pathlib import Path
import subprocess


ROOT = Path(__file__).resolve().parents[2]
PICKER = ROOT / 'local/bin/quasar-share-picker'
HELPER = ROOT / 'local/bin/quasar-share-fallback'
loader = importlib.machinery.SourceFileLoader('quasar_share_picker_test', str(PICKER))
spec = importlib.util.spec_from_loader(loader.name, loader)
picker = importlib.util.module_from_spec(spec)
loader.exec_module(picker)


def test_picker_parses_sources_without_losing_unicode():
    assert picker.outputs('9:Virtual-1:0:0:1280:800;4:éDP:1280:0:100:100;') == ['Virtual-1', 'éDP']
    assert picker.windows('42[HC>]Editor[HT>]Notes[HE>]0x42[HA>]') == [('42', 'Notes')]
    assert picker.workspaces('7[HN>]4:éDP[HM>]1:9:Virtual-1[HE>]') == [('7', 'éDP')]


def test_picker_returns_only_a_selected_source(tmp_path):
    fake = tmp_path / 'zenity'
    fake.write_text('#!/bin/sh\nprintf "%s\\n" "$CHOSEN"\n')
    fake.chmod(0o755)
    env = dict(os.environ, PATH=str(tmp_path) + ':' + os.environ['PATH'],
               XDPH_OUTPUT_SHARING_LIST='9:Virtual-1:0:0:1280:800;', CHOSEN='screen:Virtual-1')
    result = subprocess.run([str(PICKER)], env=env, text=True, capture_output=True, check=True)
    assert result.stdout == '[SELECTION]/screen:Virtual-1\n'
    result = subprocess.run([str(PICKER)], env=env | {'CHOSEN': 'screen:unknown'}, text=True, capture_output=True)
    assert result.returncode != 0 and result.stdout == ''


def test_region_selection_and_cancel(tmp_path):
    for name, body in [('zenity', 'printf "region\\n"'),
                       ('slurp', 'printf "%s\\n" "$REGION"')]:
        executable = tmp_path / name
        executable.write_text('#!/bin/sh\n' + body + '\n')
        executable.chmod(0o755)
    env = dict(os.environ, PATH=str(tmp_path) + ':' + os.environ['PATH'],
               XDPH_OUTPUT_SHARING_LIST='9:Virtual-1:0:0:1280:800;',
               REGION='Virtual-1 100 200 410 273')
    result = subprocess.run([str(PICKER)], env=env, text=True, capture_output=True, check=True)
    assert result.stdout == '[SELECTION]/region:Virtual-1@100,200,410,273\n'
    for bad in ('', 'unknown 100 200 410 273', 'Virtual-1 -1 0 10 10', 'Virtual-1 0 0 0 10'):
        result = subprocess.run([str(PICKER)], env=env | {'REGION': bad}, text=True, capture_output=True)
        assert result.returncode != 0 and result.stdout == ''


def test_opt_in_preserves_existing_or_modified_config(tmp_path):
    installed = tmp_path / '.local/bin/quasar-share-picker'
    installed.parent.mkdir(parents=True)
    installed.write_text('#!/bin/sh\n')
    installed.chmod(0o755)
    fake = tmp_path / 'bin/zenity'
    fake.parent.mkdir()
    fake.write_text('#!/bin/sh\n')
    fake.chmod(0o755)
    env = dict(os.environ, HOME=str(tmp_path), XDG_CONFIG_HOME=str(tmp_path / '.config'),
               PATH=str(fake.parent) + ':' + os.environ['PATH'])
    run = lambda action: subprocess.run([str(HELPER), action], env=env, text=True, capture_output=True)
    config = tmp_path / '.config/hypr/xdph.conf'
    assert run('on').returncode == 0
    original = config.read_text()
    assert 'force_shm = 1' in original and str(installed) in original
    config.write_text(original + '# user change\n')
    assert run('off').returncode != 0 and config.exists()
    config.write_text(original)
    assert run('off').returncode == 0 and not config.exists()
    config.write_text('user config\n')
    assert run('on').returncode != 0 and config.read_text() == 'user config\n'


def test_unified_entry_enables_and_disables_fallback(tmp_path):
    installed = tmp_path / '.local/bin/quasar-share-picker'
    installed.parent.mkdir(parents=True)
    installed.write_text('#!/bin/sh\n')
    installed.chmod(0o755)
    fake = tmp_path / 'bin/zenity'
    fake.parent.mkdir()
    fake.write_text('#!/bin/sh\n')
    fake.chmod(0o755)
    env = dict(os.environ, HOME=str(tmp_path), XDG_CONFIG_HOME=str(tmp_path / '.config'),
               PATH=str(fake.parent) + ':' + os.environ['PATH'])
    entry = ROOT / 'install.sh'
    subprocess.run([str(entry), '--share-fallback', 'on'], env=env, capture_output=True, check=True)
    assert (tmp_path / '.config/hypr/xdph.conf').is_file()
    subprocess.run([str(entry), '--share-fallback', 'off'], env=env, capture_output=True, check=True)
    assert not (tmp_path / '.config/hypr/xdph.conf').exists()
