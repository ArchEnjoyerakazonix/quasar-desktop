#!/usr/bin/env bash
set -euo pipefail
source_dir=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
# Preserve the original configuration-only entry points for existing scripts.
case "${1:-}" in
  --check|--install) exec "$source_dir/installer/install-config.sh" "$@" ;;
  --status) shift; exec "$source_dir/local/bin/quasar-check" "$@" ;;
  --list-backups) shift; exec "$source_dir/local/bin/quasar-restore" --list "$@" ;;
  --restore) shift; exec "$source_dir/local/bin/quasar-restore" --restore "$@" ;;
  --share-fallback) shift; exec "$source_dir/local/bin/quasar-share-fallback" "$@" ;;
  --help|-h)
    printf '%s\n' 'Installation, status and recovery:' \
      '  ./install.sh [--full] [--local-model MODEL]' \
      '  ./install.sh --status' \
      '  ./install.sh --list-backups' \
      '  ./install.sh --restore BACKUP_NAME [--dry-run|--yes]'
    printf '%s\n' '  ./install.sh --share-fallback on|off'
    exec "$source_dir/setup-arch.sh" --help ;;
  *) exec "$source_dir/setup-arch.sh" "$@" ;;
esac
