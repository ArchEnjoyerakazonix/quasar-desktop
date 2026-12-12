#!/usr/bin/env python3
"""Apply a fully prepared staging tree with per-path backups and rollback."""
import datetime
import json
import os
import shutil
import sys
import tempfile
from pathlib import Path

if len(sys.argv) != 3:
    raise SystemExit('Usage: deploy.py STAGING_HOME TARGET_HOME')
stage = Path(sys.argv[1]).resolve(strict=True)
home = Path(sys.argv[2]).resolve(strict=True)
if stage == home or stage in home.parents or home in stage.parents:
    raise SystemExit('Staging and target homes must be separate.')

# These are complete components. Existing directories are replaced as a unit,
# and saved whole so stale Hyprland/QML files cannot override the new config.
components = [Path('.config/hypr'), Path('.config/quickshell/quasar'),
              Path('.config/quickshell/chibi-pet'), Path('.local/share/quasar')]
entries = []
for relative in components:
    if not (stage / relative).is_dir():
        raise SystemExit(f'Missing staged component: {relative}')
    entries.append(relative)

# Other resources (executables, service, icons, desktop entries) are merged
# one file at a time, so unrelated applications and user data stay intact.
for base in (Path('.local/bin'), Path('.local/lib'), Path('.local/libexec'),
             Path('.local/share'), Path('.config/systemd/user')):
    source = stage / base
    if not source.is_dir():
        continue
    for parent, dirs, files in os.walk(source, followlinks=False):
        parent = Path(parent)
        dirs[:] = [d for d in dirs if (parent / d).relative_to(stage) not in components]
        for name in files + [d for d in dirs if (parent / d).is_symlink()]:
            rel = (parent / name).relative_to(stage)
            if rel not in entries:
                entries.append(rel)
        dirs[:] = [d for d in dirs if not (parent / d).is_symlink()]

# Ship selected bundled avatars without ever replacing an existing user avatar.
avatars = stage / '.local/state/chibi-pet/avatars'
if avatars.is_dir():
    for avatar in sorted(avatars.iterdir()):
        rel = avatar.relative_to(stage)
        if not ((home / rel).exists() or (home / rel).is_symlink()):
            entries.append(rel)

def present(path):
    return path.exists() or path.is_symlink()

# Refuse parent symlinks: an existing config cannot redirect writes outside HOME.
for rel in entries + [Path('.local/state/quasar-installer/backups/placeholder')]:
    parent = (home / rel).parent
    while parent != home:
        if parent.is_symlink():
            raise SystemExit(f'Refusing symlinked parent: {parent}')
        if present(parent) and not parent.is_dir():
            raise SystemExit(f'Parent is not a directory: {parent}')
        parent = parent.parent

state = home / '.local/state/quasar-installer/backups'
state.mkdir(parents=True, exist_ok=True)
backup = Path(tempfile.mkdtemp(prefix=datetime.datetime.now().strftime('%Y%m%d-%H%M%S-'), dir=state))
completed = []
try:
    for rel in entries:
        src, dst, old = stage / rel, home / rel, backup / rel
        dst.parent.mkdir(parents=True, exist_ok=True)
        had_old = present(dst)
        if had_old:
            old.parent.mkdir(parents=True, exist_ok=True)
            shutil.move(str(dst), str(old))
        completed.append((rel, had_old))
        if src.is_symlink():
            dst.symlink_to(os.readlink(src))
        elif src.is_dir():
            shutil.copytree(src, dst, symlinks=True)
        else:
            shutil.copy2(src, dst)
    (backup / 'manifest.json').write_text(json.dumps({
        'target_home': str(home),
        'entries': [{'path': str(p), 'previously_existed': old} for p, old in completed],
    }, indent=2) + '\n')
except BaseException:
    for rel, had_old in reversed(completed):
        dst, old = home / rel, backup / rel
        if dst.is_symlink() or dst.is_file(): dst.unlink(missing_ok=True)
        elif dst.is_dir(): shutil.rmtree(dst)
        if had_old and present(old):
            dst.parent.mkdir(parents=True, exist_ok=True)
            shutil.move(str(old), str(dst))
    raise
print(f'Configuration installed. Backup: {backup}')
