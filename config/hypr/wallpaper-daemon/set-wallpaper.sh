#!/usr/bin/env bash
set -eu
if [ "$#" -lt 2 ] || [ "$#" -gt 3 ]; then
    echo 'Usage: set-wallpaper.sh <workspace_id> <monitor> [wallpaper]' >&2
    exit 2
fi
wallpaper=${3:-}
if [ -z "$wallpaper" ] && [ -d "$HOME/.config/wallpapers/defaults" ]; then
    wallpaper=$(find "$HOME/.config/wallpapers/defaults" -type f -print0 | shuf -z -n 1 | tr -d '\0')
fi
if [ -z "$wallpaper" ]; then echo 'No wallpaper specified or available in defaults' >&2; exit 1; fi
exec python3 "$HOME/.config/hypr/wallpaper-daemon/workspace_wallpaper.py" set "$1" "$2" "$wallpaper"
