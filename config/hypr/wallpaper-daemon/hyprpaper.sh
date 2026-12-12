#!/bin/bash

# Define variables
hyprdir=$HOME/.config/hypr
monitor=$1
wallpaper=$2 # This is passed as an argument to the script

# Играем с локальной копии, а не с облачного пути: ~/GoogleDrive поднимается
# только к сорок пятой секунде после входа, и до тех пор файла нет. Пусто —
# значит играть пока нечего, и второй заход сделает сторож.
wallpaper="$("$hyprdir/wallpaper-daemon/local-copy.sh" "$wallpaper")"
if [ -z "$wallpaper" ]; then
    exit 0
fi

# Stop any running mpvpaper instance when switching to static wallpaper
pkill -u "$(id -u)" -x mpvpaper 2>/dev/null || true
sleep 0.2

# Ensure awww-daemon / swww-daemon is running.
#
# --no-cache matters: a freshly started daemon otherwise reads its per-output
# cache (~/.cache/awww/<ver>/<output>) about a second after startup and paints
# whatever static wallpaper was up last. Switching static -> video -> static
# kills the daemon, so the next static start would resurrect the OLD image and
# overwrite the one just picked.
if ! pgrep -x awww-daemon >/dev/null && ! pgrep -x swww-daemon >/dev/null; then
    if command -v awww-daemon >/dev/null 2>&1; then
        awww-daemon --no-cache &
    else
        swww-daemon --no-cache &
    fi
    # Wait for the socket instead of guessing: a fixed sleep is either a stall
    # or a race depending on how busy the machine is.
    for _ in $(seq 1 40); do
        if awww query >/dev/null 2>&1 || swww query >/dev/null 2>&1; then
            break
        fi
        sleep 0.05
    done
fi

# Apply wallpaper via awww / swww
if [ -n "$monitor" ]; then
    awww img --outputs "$monitor" "$wallpaper" 2>/dev/null || awww img "$wallpaper" 2>/dev/null || swww img "$wallpaper" 2>/dev/null || exit 1
else
    awww img "$wallpaper" 2>/dev/null || swww img "$wallpaper" 2>/dev/null || exit 1
fi

sleep 0.3

# Set wallpaper theme if script exists
if [ -f "$hyprdir/theme/scripts/wal-theme.sh" ]; then
    "$hyprdir/theme/scripts/wal-theme.sh" "$wallpaper" 2>/dev/null || true
fi
