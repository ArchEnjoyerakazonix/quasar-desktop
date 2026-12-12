#!/usr/bin/env bash
# zen-drawer.sh — Controller for docked Zen Browser in Quasar LeftCenter
set -euo pipefail

ACTION="${1:-toggle}"
URL="${2:-}"
WIDTH="${3:-700}"
DRAWER_PROFILE="${XDG_DATA_HOME:-$HOME/.local/share}/zen-drawer-profile"
mkdir -p "$DRAWER_PROFILE"

get_status() {
    local client
    client=$(hyprctl clients -j | jq -c '.[] | select(.class == "zen-drawer")' 2>/dev/null | head -n 1 || true)
    if [[ -z "$client" ]]; then
        echo "not_running"
    else
        local ws
        ws=$(echo "$client" | jq -r '.workspace.name // ""')
        if [[ "$ws" == "special:zen_drawer" ]]; then
            echo "hidden"
        else
            echo "visible"
        fi
    fi
}

show_drawer() {
    local target_url="${1:-}"
    local target_width="${2:-$WIDTH}"
    local status
    status=$(get_status)

    if [[ "$status" == "not_running" ]]; then
        if [[ -n "$target_url" ]]; then
            (zen-browser --new-instance --profile "$DRAWER_PROFILE" --name zen-drawer "$target_url" </dev/null >/dev/null 2>&1 &) & disown -a 2>/dev/null || true
        else
            (zen-browser --new-instance --profile "$DRAWER_PROFILE" --name zen-drawer </dev/null >/dev/null 2>&1 &) & disown -a 2>/dev/null || true
        fi
        return 0
    fi

    # Browser already running: unhide, dock to active monitor, and pin
    hyprctl repl "
local mon = hl.get_active_monitor()
local target_x = mon.x + 396
local target_y = mon.y + 32
local target_w = tonumber('${target_width}') or 700
local win = nil
for _, w in ipairs(hl.get_windows()) do
    if w.class == 'zen-drawer' then win = w break end
end
if win then
    hl.dispatch(hl.dsp.window.move({ workspace = mon.active_workspace.id, follow = false, window = 'address:' .. win.address }))
    hl.dispatch(hl.dsp.window.resize({ x = target_w, y = 1044, window = 'address:' .. win.address }))
    hl.dispatch(hl.dsp.window.move({ x = target_x, y = target_y, relative = false, window = 'address:' .. win.address }))
    if not win.pinned then
        hl.dispatch(hl.dsp.focus({ window = 'address:' .. win.address }))
        hl.dispatch(hl.dsp.window.pin())
    end
    hl.dispatch(hl.dsp.focus({ window = 'address:' .. win.address }))
end
" >/dev/null 2>&1

    if [[ -n "$target_url" ]]; then
        zen-browser --profile "$DRAWER_PROFILE" "$target_url" >/dev/null 2>&1 &
    fi
}

focus_tab() {
    local target_url="${1:-}"
    local target_title="${2:-}"
    local target_width="${3:-$WIDTH}"
    local status
    status=$(get_status)

    if [[ "$status" == "not_running" ]]; then
        if [[ -n "$target_url" ]]; then
            (zen-browser --new-instance --profile "$DRAWER_PROFILE" --name zen-drawer "$target_url" </dev/null >/dev/null 2>&1 &) & disown -a 2>/dev/null || true
        else
            (zen-browser --new-instance --profile "$DRAWER_PROFILE" --name zen-drawer </dev/null >/dev/null 2>&1 &) & disown -a 2>/dev/null || true
        fi
        return 0
    fi

    # Unhide, dock and focus existing window without launching another zen process
    hyprctl repl "
local mon = hl.get_active_monitor()
local target_x = mon.x + 396
local target_y = mon.y + 32
local target_w = tonumber('${target_width}') or 700
local win = nil
local candidate_title = [==[${target_title}]==]

if #candidate_title > 0 then
    for _, w in ipairs(hl.get_windows()) do
        if (w.class == 'zen-drawer' or w.class == 'zen-browser' or w.class == 'zen') and string.find(w.title or '', candidate_title, 1, true) then
            win = w
            break
        end
    end
end

if not win then
    for _, w in ipairs(hl.get_windows()) do
        if w.class == 'zen-drawer' or w.class == 'zen-browser' or w.class == 'zen' then
            win = w
            break
        end
    end
end

if win then
    hl.dispatch(hl.dsp.window.move({ workspace = mon.active_workspace.id, follow = false, window = 'address:' .. win.address }))
    hl.dispatch(hl.dsp.window.resize({ x = target_w, y = 1044, window = 'address:' .. win.address }))
    hl.dispatch(hl.dsp.window.move({ x = target_x, y = target_y, relative = false, window = 'address:' .. win.address }))
    if not win.pinned then
        hl.dispatch(hl.dsp.focus({ window = 'address:' .. win.address }))
        hl.dispatch(hl.dsp.window.pin())
    end
    hl.dispatch(hl.dsp.focus({ window = 'address:' .. win.address }))
end
" >/dev/null 2>&1
}

hide_drawer() {
    local status
    status=$(get_status)
    if [[ "$status" != "visible" ]]; then
        return 0
    fi

    hyprctl repl "
for _, w in ipairs(hl.get_windows()) do
    if w.class == 'zen-drawer' then
        if w.pinned then
            hl.dispatch(hl.dsp.focus({ window = 'address:' .. w.address }))
            hl.dispatch(hl.dsp.window.pin())
        end
        hl.dispatch(hl.dsp.window.move({ workspace = 'special:zen_drawer', follow = false, window = 'address:' .. w.address }))
        break
    end
end
" >/dev/null 2>&1
}

close_drawer() {
    hyprctl repl "
for _, w in ipairs(hl.get_windows()) do
    if w.class == 'zen-drawer' or w.class == 'zen-browser' or w.class == 'zen' then
        hl.dispatch(hl.dsp.window.close({ window = 'address:' .. w.address }))
    end
end
" >/dev/null 2>&1 || true
    sleep 0.2
    pkill -TERM -f "/opt/zen-browser-bin/zen-bin" >/dev/null 2>&1 || true
}

case "$ACTION" in
    status)
        get_status
        ;;
    show)
        show_drawer "$URL" "$WIDTH"
        ;;
    hide)
        hide_drawer
        ;;
    toggle)
        cur_status=$(get_status)
        if [[ "$cur_status" == "visible" ]]; then
            hide_drawer
        else
            show_drawer "$URL" "$WIDTH"
        fi
        ;;
    close)
        close_drawer
        ;;
    resize)
        target_w="${2:-700}"
        hyprctl repl "
for _, w in ipairs(hl.get_windows()) do
    if w.class == 'zen-drawer' then
        hl.dispatch(hl.dsp.window.resize({ x = ${target_w}, y = 1044, window = 'address:' .. w.address }))
        break
    end
end
" >/dev/null 2>&1
        ;;
    open)
        show_drawer "$URL" "$WIDTH"
        ;;
    focus|activate)
        focus_tab "$URL" "${3:-}" "${4:-$WIDTH}"
        ;;
    *)
        echo "Usage: $0 {status|show|hide|toggle|close|resize <width>|open <url>|focus <url> <title>}"
        exit 1
        ;;
esac
