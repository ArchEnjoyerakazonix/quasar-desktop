#!/usr/bin/env bash
# Restore a user-selected still image, or use the bundled first-run background.
set -eu
# Do not replace a wallpaper already provided by another application.
if pgrep -u "$(id -u)" -x mpvpaper >/dev/null || pgrep -u "$(id -u)" -x hyprpaper >/dev/null; then
    exit 0
fi
state="${XDG_STATE_HOME:-$HOME/.local/state}/quasar/wallpaper"
legacy="$HOME/.config/hypr/wallpaper-daemon/config/current.conf"
wallpaper=""
if [ -r "$state" ]; then IFS= read -r wallpaper < "$state" || true
elif [ -r "$legacy" ]; then IFS= read -r wallpaper < "$legacy" || true
fi
if [ ! -f "$wallpaper" ]; then wallpaper="$HOME/.local/share/quasar/default-wallpaper.png"; fi
[ -f "$wallpaper" ] || exit 0
case "${wallpaper,,}" in
    *.mp4|*.webm|*.mkv|*.avi|*.mov)
        command -v mpvpaper >/dev/null || { printf 'Video wallpaper requires mpvpaper.\n' >&2; exit 1; }
        exec bash "$HOME/.config/hypr/wallpaper-daemon/mpvpaper.sh" ALL "$wallpaper"
        ;;
esac
command -v awww >/dev/null && command -v awww-daemon >/dev/null || exit 0
if awww query 2>/dev/null | grep -q 'currently displaying: image:'; then
    exit 0
fi
if ! awww query >/dev/null 2>&1; then
    awww-daemon --no-cache >/dev/null 2>&1 &
fi
for ((attempt=0; attempt<100; attempt++)); do
    if awww query >/dev/null 2>&1 && awww img --transition-type none "$wallpaper" >/dev/null 2>&1; then
        exit 0
    fi
    sleep 0.1
done
printf 'Wallpaper daemon did not become ready.\n' >&2
exit 1
