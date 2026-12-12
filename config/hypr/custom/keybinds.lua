hl.bind("CTRL+SUPER+ALT+Slash", hl.dsp.exec_cmd("xdg-open ~/.config/hypr/custom/keybinds.lua"), {description = "Edit user keybinds"} )
hl.bind("SUPER + A", hl.dsp.exec_cmd("kitty"), { description = "App: Kitty Terminal" })
hl.bind("SUPER + I", hl.dsp.exec_cmd((os.getenv("HOME") .. "/.local/bin/quasar-control-center")), { description = "Settings: Quasar Control Center" })
hl.bind("SUPER + Q", hl.dsp.exec_cmd((os.getenv("HOME") .. "/.config/hypr/scripts/close_window.sh")), { description = "Window: Smart Close" })
hl.bind("SUPER + Z", hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" }), { description = "Window: Fullscreen" })
local function launchWallpaperPicker()
    hl.dispatch(hl.dsp.global("quickshell:searchToggleReleaseInterrupt"))
    hl.dispatch(hl.dsp.exec_cmd((os.getenv("HOME") .. "/.config/hypr/scripts/wallpaper-picker.sh")))
end

hl.bind("SUPER + W", launchWallpaperPicker, { description = "App: QuickSwitcher Wallpaper Hub" })
hl.bind("CTRL + SUPER + W", launchWallpaperPicker, { description = "Wallpaper: ArchEclipse Dynamic Picker" })
hl.bind("SUPER + ALT + W", launchWallpaperPicker, { description = "Wallpaper: ArchEclipse Dynamic Picker" })
hl.bind("SUPER + ALT + V", hl.dsp.exec_cmd((os.getenv("HOME") .. "/.config/hypr/scripts/screen_vision.py")), { description = "JARVIS: Multimodal Screen Vision AI" })
hl.bind("SUPER + ALT + O", hl.dsp.exec_cmd((os.getenv("HOME") .. "/.config/hypr/scripts/toggle_oled_shader.sh")), { description = "Display: Toggle OLED Emulation Shader" })
hl.bind("SUPER + F", hl.dsp.exec_cmd("dolphin"), { description = "App: Dolphin File Manager" })

-- Screenshot Tool: Quasar Freeze-Before-Selection Pipeline (Native Zero-Latency Dispatch)
hl.bind("SUPER + SHIFT + S", hl.dsp.exec_cmd((os.getenv("HOME") .. "/.local/bin/quasar-screenshot")), { description = "Utilities: Screen snip" })
hl.unbind("SUPER + SHIFT + X")
hl.bind("SUPER + SHIFT + X", hl.dsp.exec_cmd((os.getenv("HOME") .. "/.local/bin/quasar-ocr")), { description = "Utilities: Screen snip to text (OCR)" })

-- Application Manager (Quasar Launcher): Super+Space, Super+D, Super+R, Alt+Space
-- Снимаем перехват прямого нажатия Win (workspaceNumber), оставляя только чистый релиз-тап
hl.unbind("SUPER_L")
hl.unbind("SUPER_R")

local toggleQuasarCmd = (os.getenv("HOME") .. "/.local/bin/launch_quasar.sh")
local function launchQuasarApp()
    hl.dispatch(hl.dsp.global("quickshell:searchToggleReleaseInterrupt"))
    hl.dispatch(hl.dsp.exec_cmd(toggleQuasarCmd))
end

hl.unbind("SUPER + space")
hl.unbind("SUPER + D")
hl.unbind("SUPER + R")
hl.unbind("ALT + space")

hl.bind("SUPER + space", launchQuasarApp, { description = "Launcher: Toggle Quasar Launcher (Application Manager)" })
hl.bind("SUPER + D", launchQuasarApp, { description = "Launcher: Toggle Quasar Launcher" })
hl.bind("SUPER + R", launchQuasarApp, { description = "Launcher: Toggle Quasar Launcher" })
hl.bind("ALT + space", launchQuasarApp, { description = "Launcher: Toggle Quasar Launcher" })
hl.bind("SUPER + P", hl.dsp.exec_cmd("claude-desktop"), { description = "App: Claude" })


-- Hardware Power Button handler
hl.bind("XF86PowerOff", hl.dsp.exec_cmd((os.getenv("HOME") .. "/.local/bin/quasar-session-dialog")), { locked = true, description = "System: Quasar Session Dialog" })
hl.bind("CTRL + ALT + Delete", hl.dsp.exec_cmd((os.getenv("HOME") .. "/.local/bin/quasar-session-dialog")), { locked = true, description = "System: Quasar Session Dialog" })

-- Голосовой собеседник: поднять и погасить. SUPER+H — «hey»; проверено, что
-- сочетание свободно, в отличие от G, где уже стоит Claude.
hl.bind("SUPER + H", hl.dsp.exec_cmd("qs -c quasar ipc call companion toggle"), { description = "AI: Toggle voice companion" })

-- Push-to-talk для голосового компаньона. Два бинда, а не один: bind ловит
-- нажатие, bindr (release = true) — отпускание. Перехватывать клавиатуру
-- самим нельзя, на Wayland это потребовало бы доступа к evdev.
--
-- Сначала снимаем всё чужое с этой клавиши. В базовом hyprland/keybinds.lua
-- на неё повешен глобальный ярлык quickshell:overlayToggle, которого в
-- оболочке не объявлено вовсе, — и грузится он раньше нашего. Снимаем здесь,
-- а не правим базовый файл: тот при обновлении вернёт своё.
hl.unbind("SUPER + G")
hl.bind("SUPER + G", hl.dsp.exec_cmd("qs -c quasar ipc call companion talkStart"), { description = "AI: Push-to-talk (зажать)" })
hl.bind("SUPER + G", hl.dsp.exec_cmd("qs -c quasar ipc call companion talkEnd"), { description = "AI: Push-to-talk (отпустить)", release = true })

-- Правый Alt больше не кнопка «говорить». Раскладка переключается по
-- Alt+Shift (grp:alt_shift_toggle), и каждое такое нажатие правым Alt
-- поднимало голосового компаньона: зажатие при выключенном собеседнике
-- его запускает. Говорить — SUPER+G.

-- Жесты с веб-камеры. Выключены по умолчанию: камеру не включают без спроса,
-- и в отличие от микрофона её работа не всегда видна по индикатору.
hl.bind("SUPER + SHIFT + G", hl.dsp.exec_cmd("qs -c quasar ipc call gestures toggle"), { description = "AI: Жесты с камеры" })

-- Левый центр. Из букв с SUPER свободны были только U и Y.
hl.bind("SUPER + U", hl.dsp.exec_cmd("qs -c quasar ipc call leftcenter toggle"),
        { description = "Panel: Left centre" })

-- Музыкальный аудио-визуализатор (Kurve Audio Visualizer): показать / скрыть плавающее окно
hl.unbind("SUPER + M")
hl.bind("SUPER + M", hl.dsp.exec_cmd("qs -c quasar ipc call visualizer toggle"),
        { description = "Music: Toggle Audio Visualizer" })
