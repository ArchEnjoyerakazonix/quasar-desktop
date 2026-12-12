hl.on("hyprland.start", function ()
    hl.exec_cmd("/usr/lib/polkit-kde-authentication-agent-1")
    hl.exec_cmd((os.getenv("HOME") .. "/.local/bin/quasar --daemon"))
    hl.exec_cmd("qs -c chibi-pet -d")
    -- Сторож оболочки. Hyprland падает при переключении мониторов и
    -- поднимается сам, а его клиенты — нет: рабочий стол остаётся без бара и
    -- дока, и это выглядит как «половина функций отвалилась». Сторож
    -- возвращает их за несколько секунд.
    hl.exec_cmd("$HOME/.config/hypr/custom/scripts/quasar-watchdog.sh")
end)
