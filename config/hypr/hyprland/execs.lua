-- put former exec-once commands inside the func and former exec commands outside
hl.on("hyprland.start", function ()

    -- Bar, wallpaper
    hl.exec_cmd("$HOME/.config/hypr/hyprland/scripts/start_geoclue_agent.sh")
    hl.exec_cmd("qs -c $qsConfig")
    hl.exec_cmd("\"$HOME/.local/bin/quasar-check\" --notify-once")
    hl.exec_cmd("python3 \"$HOME/.config/hypr/wallpaper-daemon/workspace_wallpaper.py\" watch")
    hl.exec_cmd("command -v hyprlax >/dev/null && hyprlax -c $HOME/.config/hyprlax/config.toml")

    -- Core components (authentication, lock screen, notification daemon)
    hl.exec_cmd("gnome-keyring-daemon --start --components=secrets")
    hl.exec_cmd("[ ! -f $HOME/.config/hypr/disable_hypridle ] && hypridle")
    hl.exec_cmd("dbus-update-activation-environment --all")
    hl.exec_cmd("sleep 1 && dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP && systemctl --user restart xdg-desktop-portal-hyprland && systemctl --user restart xdg-desktop-portal")

    -- Audio
    hl.exec_cmd("easyeffects --hide-window --service-mode")

    -- Clipboard: history
    --hl.exec_cmd("wl-paste --watch cliphist store")
    hl.exec_cmd("wl-paste --type text --watch bash -c 'cliphist store && qs -c $qsConfig ipc call cliphistService update'")
    hl.exec_cmd("wl-paste --type image --watch bash -c 'cliphist store && qs -c $qsConfig ipc call cliphistService update'")

    -- Cursor
    hl.exec_cmd("if [ -d /usr/share/icons/Bibata-Modern-Classic ] || [ -d \"$HOME/.local/share/icons/Bibata-Modern-Classic\" ] || [ -d \"$HOME/.icons/Bibata-Modern-Classic\" ]; then hyprctl setcursor Bibata-Modern-Classic 24; fi")

    -- JARVIS Autonomous Services (Voice Daemon + Real-Time Memory Event Hub)
end)
