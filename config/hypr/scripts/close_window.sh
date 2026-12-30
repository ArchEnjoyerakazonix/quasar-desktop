#!/usr/bin/env bash
# Smart window closer for Hyprland 0.57+ (Lua dispatcher API)

ACTIVE_CLASS=$(hyprctl activewindow -j 2>/dev/null | jq -r '.class // empty')

hyprctl dispatch 'hl.dsp.window.close()' >/dev/null 2>&1

if [[ "$ACTIVE_CLASS" =~ [Aa]ntigravity ]]; then
    sleep 0.3
    REMAINING=$(hyprctl clients -j 2>/dev/null | jq '[.[] | select((.class // "") | test("antigravity"; "i"))] | length' 2>/dev/null || echo 1)
    if [[ "${REMAINING:-1}" -eq 0 ]]; then
        pkill -9 -x "antigravity" 2>/dev/null || true
        pkill -9 -f "resources/bin/language_server" 2>/dev/null || true
    fi
fi
