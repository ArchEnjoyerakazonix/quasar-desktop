#!/usr/bin/env bash
# Расстановка мониторов при подключении и отключении.
#
# Раньше здесь стояло `hyprctl keyword monitor "..."`. У этой сборки Hyprland
# новый разборщик конфига, и он такую команду отвергает:
#
#     keyword can't work with non-legacy parsers. Use eval.
#
# То есть скрипт молча не делал ничего: экран оставался там, куда его положил
# Hyprland сам, окна открывались не пойми где, а выглядело это как «беда с
# двумя мониторами». Проверено дословным выполнением его же строки.
#
# Рабочая замена — hyprctl eval с тем же вызовом, что и в конфиге.

exec 200>/tmp/auto_monitor_switch.lock
flock -n 200 || exit 0

# Режим не задаём числом. В конфиге стояло 143.98, здесь было 240.00 — для
# одного и того же монитора, и оба не могут быть правдой. "preferred" значит
# «лучший, какой монитор сам объявит», и спорить тут не с чем.
place() {
    local output="$1" position="$2"
    hyprctl eval "hl.monitor({ output = \"$output\", mode = \"preferred\", position = \"$position\", scale = 1 })" \
        >/dev/null 2>&1
}

external_connected() {
    local status_file
    for status_file in /sys/class/drm/card*-*/status; do
        [[ "$status_file" == *"eDP"* ]] && continue
        [ -f "$status_file" ] || continue
        [ "$(cat "$status_file" 2>/dev/null)" = "connected" ] && return 0
    done
    return 1
}

# Довод называется action, а не state.
#
# С `state = "on"` диспетчер просто не видит, что от него хотят, и гасит экран.
# Проверено дословно на живом композиторе: action -> dpms=true, state ->
# dpms=false. Отсюда и брался чёрный экран после загрузки, который оживал от
# первого щелчка мышью: рабочий стол был поднят, панель — выключена.
detect_external_output() {
    local status_file name
    for status_file in /sys/class/drm/card*-*/status; do
        [[ "$status_file" == *"eDP"* ]] && continue
        [ -f "$status_file" ] || continue
        if [ "$(cat "$status_file" 2>/dev/null)" = "connected" ]; then
            name="$(basename "$(dirname "$status_file")")"
            # Strip cardN- prefix (e.g. card1-HDMI-A-1 -> HDMI-A-1)
            echo "${name#card*-}"
            return 0
        fi
    done
    return 1
}

detect_internal_output() {
    local status_file name
    for status_file in /sys/class/drm/card*-*eDP*/status; do
        [ -f "$status_file" ] || continue
        name="$(basename "$(dirname "$status_file")")"
        echo "${name#card*-}"
        return 0
    done
    echo "eDP-1"
}

handle_event() {
    local ext_out int_out
    int_out="$(detect_internal_output)"
    if ext_out="$(detect_external_output)"; then
        # External display as primary, internal panel to its left.
        place "$ext_out" "0x0"
        place "$int_out" "-1920x0"
        hyprctl dispatch 'hl.dsp.dpms({ action = "on" })' >/dev/null 2>&1
    else
        place "$int_out" "0x0"
        hyprctl dispatch 'hl.dsp.dpms({ action = "on" })' >/dev/null 2>&1
    fi
}

# Первый прогон — только когда есть что перестраивать.
#
# Без внешнего монитора monitors.lua уже поставил ноутбучный экран при разборе
# конфига, и повторное hl.monitor() ничего не меняет, кроме одного лишнего
# перестроения режима: коннектор гаснет и зажигается заново, и это видно
# чёрной вспышкой при каждом входе. Дальше за изменениями следит цикл ниже —
# ради него скрипт и живёт.
if external_connected; then
    handle_event
fi

SOCKET="$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket2.sock"
if [ -S "$SOCKET" ]; then
    socat -U - UNIX-CONNECT:"$SOCKET" 2>/dev/null | while read -r line; do
        case "$line" in
            monitoradded*|monitorremoved*)
                # Дать выходу устояться: сразу после события он ещё не готов
                # принимать режим.
                sleep 0.3
                handle_event
                ;;
        esac
    done
fi
