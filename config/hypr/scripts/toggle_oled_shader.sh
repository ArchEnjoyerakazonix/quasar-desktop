#!/usr/bin/env bash

SHADER_PATH="$HOME/.config/hypr/shaders/oled_contrast.frag"
STATE_FILE="/tmp/oled_shader_state"

if [ -f "$STATE_FILE" ]; then
    hyprctl eval "hl.config({ decoration = { screen_shader = '' } })"
    rm -f "$STATE_FILE"
    notify-send -t 2000 -u low "OLED Emulation" "OLED Шейдер ОТКЛЮЧЕН (Обычный IPS)"
else
    hyprctl eval "hl.config({ decoration = { screen_shader = '$SHADER_PATH' } })"
    touch "$STATE_FILE"
    notify-send -t 2000 -u low "OLED Emulation" "OLED Шейдер АКТИВИРОВАН (Глубокий чёрный)"
fi
