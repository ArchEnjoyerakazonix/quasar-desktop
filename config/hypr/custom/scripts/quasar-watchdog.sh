#!/usr/bin/env bash
# Возвращает рабочий стол, когда его не стало.
#
# Hyprland падает при переключении мониторов — стек ведёт в
# CScreenshareSession::init, то есть в захват изображения окна. Композитор
# после этого поднимается сам, а его клиенты нет: экран остаётся без бара,
# дока и обоев, и выглядит это как «половина функций отвалилась». Разом
# умирают оболочка, обои и hypridle — за ними и следим.
#
# Всё поднимается теми же скриптами, что и при обычном входе: свой порядок
# запуска у этой машины уже есть, и выдумывать второй значило бы завести
# два разных рабочих стола.

set -u

# Один сторож на сессию.
#
# Hyprland прогоняет автозапуск при каждом старте, а падает не по одному разу
# — без замка сторожа копились бы штабелем, и каждый поднимал бы своё.
# Замок наследуется всем, что сторож запускает, если явно не закрыть
# дескриптор: обои, поднятые им однажды, держали quasar-watchdog.lock, и
# новый сторож после перезапуска не мог взять замок и молча выходил. Поэтому
# все запуски ниже идут с «9>&-», а у замка новое имя — старый так и висит
# на живом mpvpaper.
readonly LOCK="${XDG_RUNTIME_DIR:-/tmp}/quasar-watchdog.v2.lock"
exec 9>"$LOCK"
if ! flock -n 9; then
    exit 0
fi

readonly CONFIG="quasar"
readonly PERIOD=5
readonly LOG="${XDG_RUNTIME_DIR:-/tmp}/quasar-watchdog.log"
readonly HYPR="$HOME/.config/hypr"

say() { printf '%s %s\n' "$(date '+%H:%M:%S')" "$1" >> "$LOG"; }

# Оболочка: спрашиваем её саму по IPC, а не ищем в /proc.
#
# Раньше здесь искали процесс qs/quickshell с «quasar» в командной строке.
# Но оболочка, запущенная при входе, переписывает свою командную строку на
# голое «/usr/bin/quickshell» — сторож её не видел, считал, что оболочки нет,
# и поднимал вторую. Отсюда были две копии бара, дока и шторки друг над
# другом; убьёшь лишнюю — через пять секунд он поднимал её снова.
#
# Отвечает на IPC — значит жива, как бы её ни запустили. Зависшая и не
# отвечающая три раза подряд тоже считается мёртвой.
shell_running() {
    local i
    for i in 1 2 3; do
        timeout 3 qs -c "$CONFIG" ipc call leftcenter status >/dev/null 2>&1 9>&- && return 0
        sleep 1
    done
    return 1
}

# Quickshell can take longer than the IPC timeout to load on a first boot,
# especially on software-rendered VMs. Never start another copy while the
# original process is still starting or temporarily unresponsive.
shell_process_present() {
    pgrep -u "$(id -u)" -f '(^|/)(qs|quickshell)[[:space:]]+-c[[:space:]]+quasar([[:space:]]|$)' >/dev/null
}

# Обои: смотрим не на имя демона, а на то, есть ли они на экране. Их рисует
# кто-то один из трёх, смотря какие они — картинка или видео, — и знать,
# чей сейчас черёд, сторожу незачем.
wallpaper_present() {
    hyprctl layers -j 2>/dev/null | python3 -c "
import json, sys
try:
    data = json.load(sys.stdin)
except ValueError:
    raise SystemExit(0)          # не разобрали — не трогаем
painters = {'awww-daemon', 'mpvpaper', 'hyprpaper'}
for screen in data.values():
    for level in screen.get('levels', {}).values():
        for layer in level:
            if layer.get('namespace') in painters:
                raise SystemExit(0)
raise SystemExit(1)
"
}

restore_wallpaper() {
    python3 "$HYPR/wallpaper-daemon/workspace_wallpaper.py" sync >/dev/null 2>&1 9>&-
}

say "сторож запущен"

while true; do
    if ! shell_running; then
        if shell_process_present; then
            say "оболочка запущена, но IPC ещё не отвечает — жду"
        else
            say "оболочки нет — поднимаю"
            qs -c "$CONFIG" -d >/dev/null 2>&1 9>&-
            sleep 10
        fi
    fi

    if [ -f "$HYPR/wallpaper-daemon/workspace_wallpaper.py" ] && ! wallpaper_present; then
        say "обоев нет — возвращаю"
        restore_wallpaper
        sleep 8
    fi

    if [[ ! -f "$HOME/.config/hypr/disable_hypridle" ]] && ! pgrep -x hypridle >/dev/null 2>&1; then
        say "hypridle нет — поднимаю"
        setsid hypridle >/dev/null 2>&1 9>&- &
        sleep 3
    fi

    sleep "$PERIOD"
done
