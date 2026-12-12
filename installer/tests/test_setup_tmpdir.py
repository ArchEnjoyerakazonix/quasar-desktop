import os
from pathlib import Path
import subprocess

SETUP = Path(__file__).resolve().parents[2] / 'setup-arch.sh'


def test_staging_avoids_tempdir_inside_home(tmp_path):
    home = tmp_path / 'home'
    home.mkdir()
    local_tmp = home / 'tmp'
    local_tmp.mkdir()
    bins = tmp_path / 'bin'
    bins.mkdir()
    capture = tmp_path / 'mktemp-args'
    for name, body in {
        'pacman': '#!/bin/sh\nexit 0\n',
        'mktemp': '#!/bin/sh\nprintf "%s" "$*" > "$CAPTURE"\nexit 1\n',
    }.items():
        path = bins / name
        path.write_text(body)
        path.chmod(0o755)
    env = dict(os.environ, HOME=str(home), TMPDIR=str(local_tmp), CAPTURE=str(capture),
               PATH=str(bins) + ':' + os.environ['PATH'])
    subprocess.run([str(SETUP), '--skip-packages', '--yes'], env=env,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    assert capture.read_text().startswith('-d /var/tmp/quasar-setup.')
