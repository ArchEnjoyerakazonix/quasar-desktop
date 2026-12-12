#!/usr/bin/env bash
set -euo pipefail
source_dir=$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)
target_home=${DOTS_TARGET_HOME:-$HOME}
mode=${1:---check}
if [[ "$mode" != --check && "$mode" != --install ]]; then
  printf 'Usage: %s [--check|--install]\n' "$0" >&2; exit 2
fi
for dependency in rsync cc; do
  if ! command -v "$dependency" >/dev/null; then printf 'Missing required command: %s\n' "$dependency" >&2; exit 1; fi
done
printf 'Target home: %s\n' "$target_home"
for path in .config/quickshell/quasar .config/quickshell/chibi-pet .config/hypr .local/share/quasar; do
  if [[ -e "$target_home/$path" || -L "$target_home/$path" ]]; then
    printf 'Already exists; installer will not overwrite: %s\n' "$target_home/$path" >&2
    exit 1
  fi
done
if [[ "$mode" == --check ]]; then
  printf 'Check passed. Use --install to copy into an empty target.\n'
  exit 0
fi
mkdir -p "$target_home/.config/quickshell" "$target_home/.config/systemd/user" "$target_home/.local/bin" "$target_home/.local/share"
copy_options=(-a --exclude='__pycache__/' --exclude='*.py[cod]' --exclude='.pytest_cache/')
rsync "${copy_options[@]}" "$source_dir/config/quickshell/quasar/" "$target_home/.config/quickshell/quasar/"
rsync "${copy_options[@]}" "$source_dir/config/quickshell/chibi-pet/" "$target_home/.config/quickshell/chibi-pet/"
rsync "${copy_options[@]}" "$source_dir/config/hypr/" "$target_home/.config/hypr/"
rsync "${copy_options[@]}" "$source_dir/data/quasar/" "$target_home/.local/share/quasar/"
mkdir -p "$target_home/.local/state/chibi-pet/avatars"
rsync -a --ignore-existing "$source_dir/data/default-avatars/" "$target_home/.local/state/chibi-pet/avatars/"
rsync -a --ignore-existing "$source_dir/local/bin/" "$target_home/.local/bin/"
if [[ ! -e "$target_home/.config/systemd/user/chibi-pet.service" ]]; then
  cp "$source_dir/config/systemd/user/chibi-pet.service" "$target_home/.config/systemd/user/"
fi
cc -O2 -Wall -Wextra "$target_home/.config/quickshell/quasar/services/pdeathsig_wrapper.c" -o "$target_home/.config/quickshell/quasar/services/pdeathsig_wrapper"
printf 'Copied configuration. See README.md for optional apps, dependencies and startup.\n'
