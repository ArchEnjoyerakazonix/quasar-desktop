#!/usr/bin/env bash
#
# wallpaper.sh — Quasar pipe action: pick a desktop background.
#
# Called with no argument it prints one row per wallpaper; called again with a
# row's info payload it applies that wallpaper and prints nothing, which closes
# the launcher.
#
# Rows carry their own thumbnail through the rofi row protocol, so the menu
# shows the wallpapers instead of a list of file names. Video frames are pulled
# out once with ffmpeg and cached, so the cost is paid the first time a
# wallpaper is seen and never again.
#
# Applying is delegated to the machine's own wallpaper daemon rather than
# reimplemented: set-wallpaper.sh already knows to hand video to mpvpaper and
# stills to hyprpaper, and it is what the wallpaper hub calls too.

set -uo pipefail

THUMB_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/quasar/wallpaper-thumbs"
STATE_FILE="$HOME/.config/QuickSwitcher/state.json"
QUASAR_SETTINGS="$HOME/.config/quasar/settings.json"
SET_WALLPAPER="$HOME/.config/hypr/wallpaper-daemon/set-wallpaper.sh"
CURRENT_CONF="$HOME/.config/hypr/wallpaper-daemon/config/current.conf"

WALLPAPER_DIRS=(
    "$HOME/Pictures/Wallpapers"
    "$HOME/Pictures/wallpapers"
    "$HOME/Wallpapers"
    "$HOME/GoogleDrive/Wallpapers"
    "$HOME/.config/wallpapers"
)

is_video() {
    case "${1,,}" in
        *.mp4|*.mkv|*.webm|*.mov|*.avi|*.m4v|*.gif) return 0 ;;
        *) return 1 ;;
    esac
}

# A thumbnail name that survives two wallpapers sharing a basename.
thumb_path() {
    local sum
    sum="$(printf '%s' "$1" | cksum | cut -d' ' -f1)"
    printf '%s/%s-%s.jpg' "$THUMB_DIR" "$sum" "$(basename "${1%.*}" | tr -c 'A-Za-z0-9' '_')"
}

pretty_name() {
    basename "${1%.*}" | tr '._-' '   ' | tr -s ' '
}

# ---------------------------------------------------------------------------
# Selection round: apply and exit quietly.
# ---------------------------------------------------------------------------
if [ "$#" -ge 1 ] && [ -n "${1:-}" ]; then
    wallpaper="$1"
    [ -f "$wallpaper" ] || exit 0

    if [ -x "$SET_WALLPAPER" ]; then
        monitors="$(hyprctl monitors -j 2>/dev/null | jq -r '.[].name' 2>/dev/null)"
        [ -n "$monitors" ] || monitors="$(hyprctl monitors 2>/dev/null | awk '/^Monitor/ {print $2}')"
        for monitor in $monitors; do
            workspace="$(hyprctl monitors -j 2>/dev/null \
                | jq -r --arg m "$monitor" '.[] | select(.name == $m) | .activeWorkspace | if .id > 0 then (.id | tostring) elif (.name | startswith("special:") | not) then "name:" + .name else empty end' 2>/dev/null)"
            [ -n "$workspace" ] && [ "$workspace" != "null" ] || continue
            "$SET_WALLPAPER" "$workspace" "$monitor" "$wallpaper" >/dev/null 2>&1
        done
    fi

    mkdir -p "$(dirname "$CURRENT_CONF")" && printf '%s\n' "$wallpaper" > "$CURRENT_CONF"

    # Tell the two things that track what is on screen: the wallpaper hub's
    # state, and the shell, whose palette is derived from the wallpaper.
    python3 - "$wallpaper" "$STATE_FILE" "$QUASAR_SETTINGS" <<'PYTHON' >/dev/null 2>&1
import json, os, sys

wallpaper, state_file, settings_file = sys.argv[1], sys.argv[2], sys.argv[3]

def patch(path, mutate, indent):
    try:
        data = json.load(open(path))
    except Exception:
        data = {}
    mutate(data)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    tmp = path + ".quasar.tmp"
    with open(tmp, "w") as fh:
        json.dump(data, fh, indent=indent)
    os.replace(tmp, path)

patch(state_file, lambda d: d.__setitem__("activeWallpaperPath", wallpaper), 2)

def set_path(d):
    d.setdefault("desktop", {}).setdefault("wallpaper", {})["path"] = wallpaper

if os.path.exists(settings_file):
    patch(settings_file, set_path, 4)
PYTHON
    exit 0
fi

# ---------------------------------------------------------------------------
# Menu round: one row per wallpaper, with a preview.
# ---------------------------------------------------------------------------
mkdir -p "$THUMB_DIR"

existing_dirs=()
for dir in "${WALLPAPER_DIRS[@]}"; do
    [ -d "$dir" ] && existing_dirs+=("$dir")
done
[ "${#existing_dirs[@]}" -gt 0 ] || exit 0

pending=()

while IFS= read -r wallpaper; do
    [ -n "$wallpaper" ] || continue
    thumb="$(thumb_path "$wallpaper")"

    if is_video "$wallpaper"; then
        if [ ! -s "$thumb" ]; then
            # A frame that does not exist yet is made after the menu is on
            # screen. Quasar shows the menu when the script exits, so decoding
            # seventy videos first would mean waiting for all of them.
            pending+=("$wallpaper" "$thumb")
            thumb="video-x-generic"
        fi
    else
        thumb="$wallpaper"
    fi

    # <display>\0icon\x1f<thumbnail>\x1finfo\x1f<path>\x1fcomment\x1f<folder>
    # The folder is worth showing: the same wallpaper often sits in two of
    # these directories, and otherwise the rows are indistinguishable.
    folder="$(dirname "$wallpaper")"
    folder="${folder#$HOME/}"
    printf '%s\0icon\x1f%s\x1finfo\x1f%s\x1fcomment\x1f%s\n' \
        "$(pretty_name "$wallpaper")" "$thumb" "$wallpaper" "$folder"
done < <(find -L "${existing_dirs[@]}" -maxdepth 3 -type f \
              \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \
                 -o -iname '*.gif' -o -iname '*.mp4' -o -iname '*.mkv' -o -iname '*.webm' \
                 -o -iname '*.mov' \) 2>/dev/null | sort)

# Detached, and four at a time: the previews are for the next visit, not worth
# taking the machine away from whatever the user is doing now.
if [ "${#pending[@]}" -gt 0 ]; then
    printf '%s\0' "${pending[@]}" \
        | setsid -f xargs -0 -n 2 -P 4 sh -c '
            ffmpeg -y -loglevel error -ss 2 -i "$1" -frames:v 1 -vf scale=192:-1 "$2" </dev/null \
            || ffmpeg -y -loglevel error -i "$1" -frames:v 1 -vf scale=192:-1 "$2" </dev/null
          ' sh >/dev/null 2>&1 &
fi
