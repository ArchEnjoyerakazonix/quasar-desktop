#!/bin/bash

# Define variables
# Один запускающий за раз.
#
# Обои поднимают двое: wallpaper-loop через mpvpaper.sh и этот скрипт как
# страховка. При входе оба срабатывают в одну и ту же секунду, проверка «уже
# играет» у каждого проходит раньше, чем стартует чужой проигрыватель, и на
# экране оказываются два слоя с одним и тем же видео — двойное декодирование
# ради одной картинки. Замок общий для обоих путей.
exec 9>"${XDG_RUNTIME_DIR:-/tmp}/quasar-wallpaper.lock"
# С пределом: зависший держатель не должен вешать вход в систему.
flock -w 15 9 || { echo "Wallpaper is busy" >&2; exit 1; }

hyprdir=$HOME/.config/hypr
monitor=$1
wallpaper=$2

if [ -z "$monitor" ] || [ -z "$wallpaper" ]; then
    echo "Usage: mpvpaper.sh <monitor> <wallpaper>" >&2
    exit 1
fi

# Играем с локальной копии, а не с облачного пути: ~/GoogleDrive поднимается
# только к сорок пятой секунде после входа, и до тех пор файла нет. Пусто —
# значит играть пока нечего, и второй заход сделает сторож.
wallpaper="$("$hyprdir/wallpaper-daemon/local-copy.sh" "$wallpaper")"
if [ -z "$wallpaper" ]; then
    exit 0
fi

# Check if mpvpaper is already running with the SAME video file — skip kill+restart
for pid in $(pgrep -u "$(id -u)" -x mpvpaper 2>/dev/null); do
    cmdline=$(tr '\0' ' ' < /proc/"$pid"/cmdline 2>/dev/null)
    if echo "$cmdline" | grep -qF "$wallpaper"; then
        # Already playing this exact video — nothing to do
        exit 0
    fi
done

# Kill static wallpaper daemons so mpvpaper has exclusive ownership of the background layer
pkill -u "$(id -u)" -x hyprpaper 2>/dev/null || true
pkill -u "$(id -u)" -x awww-daemon 2>/dev/null || true
pkill -u "$(id -u)" -x swww-daemon 2>/dev/null || true

# Stop any existing mpvpaper instances and wait for Wayland surface release
pkill -u "$(id -u)" -x mpvpaper 2>/dev/null || true
sleep 0.2

# Start mpvpaper with GPU acceleration, background=none (prevents white checkerboard flash on frame drop), and stable sync
# Проигрыватель запускается с 9>&-: иначе он наследует дескриптор замка и
# держит его столько, сколько живёт сам, то есть всю сессию. Второй скрипт
# тогда ждёт вечно — проверено, висел две минуты.
nohup mpvpaper -p -a FULL -o "no-audio loop hwdec=auto background=none scale=bilinear interpolation=no video-sync=audio panscan=1.0 video-scale-x=1.0 video-scale-y=1.0 video-align-x=0.5 video-align-y=0.5 load-scripts=no" "$monitor" "$wallpaper" >/dev/null 2>&1 9>&- &
wallpaper_pid=$!

sleep 0.5 # Wait for wallpaper to be set
if ! kill -0 "$wallpaper_pid" 2>/dev/null; then
    echo "Video wallpaper could not start" >&2
    exit 1
fi
if [ -f "$hyprdir/theme/scripts/wal-theme.sh" ]; then
    "$hyprdir/theme/scripts/wal-theme.sh" "$wallpaper" >/dev/null 2>&1 &
fi

exit 0

