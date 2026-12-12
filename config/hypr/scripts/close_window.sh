#!/usr/bin/env bash
# Smart window closer for Hyprland

ACTIVE_CLASS=$(hyprctl activewindow -j 2>/dev/null | jq -r '.class // empty')

if [[ "$ACTIVE_CLASS" =~ [Aa]ntigravity ]]; then
    hyprctl dispatch killactive
    sleep 0.2
    pkill -9 -x "antigravity" 2>/dev/null || true
    pkill -9 -f "resources/bin/language_server" 2>/dev/null || true
else
    hyprctl dispatch killactive
fi
