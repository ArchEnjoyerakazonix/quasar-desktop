import os
from pathlib import Path
import shutil
import subprocess

import pytest


ROOT = Path(__file__).resolve().parents[2]
INSTALL = ROOT / 'install.sh'


def test_unified_entry_exposes_full_install_options():
    result = subprocess.run([str(INSTALL), '--help'], text=True, capture_output=True, check=True)
    assert all(option in result.stdout for option in ('--full', '--local-model', '--status', '--restore', '--share-fallback'))


def test_backup_listing_does_not_create_a_backup(tmp_path):
    result = subprocess.run([str(INSTALL), '--list-backups'], env=dict(os.environ, HOME=str(tmp_path)),
                            text=True, capture_output=True, check=True)
    assert not list(tmp_path.iterdir())


@pytest.mark.skipif(not Path('/etc/arch-release').exists() or not shutil.which('pacman'),
                    reason='the full installer targets Arch Linux')
def test_full_plan_is_read_only_and_describes_optional_services(tmp_path):
    env = dict(os.environ, HOME=str(tmp_path))
    result = subprocess.run([str(INSTALL), '--plan', '--full', '--local-model', 'example:1b'],
                            env=env, text=True, capture_output=True, check=True)
    assert 'SDDM' in result.stdout and 'Bluetooth' in result.stdout and 'example:1b' in result.stdout
    assert not list(tmp_path.iterdir())


@pytest.mark.skipif(not shutil.which('rsync') or not shutil.which('cc'),
                    reason='configuration-only preflight requires rsync and a compiler')
def test_legacy_configuration_check_remains_available(tmp_path):
    env = dict(os.environ, DOTS_TARGET_HOME=str(tmp_path))
    result = subprocess.run([str(INSTALL), '--check'], env=env, text=True, capture_output=True, check=True)
    assert 'Check passed' in result.stdout
    assert not list(tmp_path.iterdir())
