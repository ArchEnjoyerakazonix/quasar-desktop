hl.window_rule({match = {class = "^(foot)$"}, opacity = "0.7 override 0.7 override"})
hl.window_rule({match = {class = "^(kitty)$"}, no_blur = true})

-- QuickSwitcher Wallpaper Hub: centered floating panel.
-- This size rule overrides whatever the app asks for, so it has to match the
-- window the app now builds — a grid panel, not the old full-width strip.
hl.window_rule({match = {title = "^(QuickSwitcher)$"}, float = true})
hl.window_rule({match = {title = "^(QuickSwitcher)$"}, size = {1180, 760}})
hl.window_rule({match = {title = "^(QuickSwitcher)$"}, center = true})
hl.window_rule({match = {title = "^(QuickSwitcher)$"}, pin = true})
hl.window_rule({match = {title = "^(QuickSwitcher)$"}, no_initial_focus = false})
-- The picker's own surface is transparent so the desktop shows through it.
-- Global blur would undo that: it runs three passes at brightness 0.75 and
-- ignores window alpha, so what came through arrived smeared and a quarter
-- darker -- which read as a dark panel rather than as nothing at all.
hl.window_rule({match = {title = "^(QuickSwitcher)$"}, no_blur = true})
-- And no border either: with the surface transparent the frame was the only
-- thing still drawing a rectangle around the grid. (The field is border_size;
-- no_border is not one this fork knows.)
hl.window_rule({match = {title = "^(QuickSwitcher)$"}, border_size = 0})


-- Quasar Theme Selector floating window rules (compact centered dialog)
hl.window_rule({match = {class = "^(quasar-theme-selector)$"}, float = true})
hl.window_rule({match = {class = "^(quasar-theme-selector)$"}, size = {"(monitor_w*0.45)", "(monitor_h*0.52)"}})
hl.window_rule({match = {class = "^(quasar-theme-selector)$"}, center = true})
hl.window_rule({match = {title = ".*Theme Studio.*"}, float = true})
hl.window_rule({match = {title = ".*Theme Studio.*"}, size = {"(monitor_w*0.45)", "(monitor_h*0.52)"}})
hl.window_rule({match = {title = ".*Theme Studio.*"}, center = true})

-- Screenshot & Overlay: Zero animation and zero blur for instant seamless freeze
hl.layer_rule({ match = { namespace = "quickshell:screenshot.*" }, no_anim = true })
hl.layer_rule({ match = { namespace = "quickshell:screenshotFreeze" }, no_anim = true })
hl.layer_rule({ match = { namespace = "quickshell:screenshotToast" }, no_anim = true })
hl.layer_rule({ match = { namespace = "slurp" }, no_anim = true })

-- Quickshell macOS Aurora Glass blur rules
hl.layer_rule({ match = { namespace = "quickshell:.*" }, blur = true })
hl.layer_rule({ match = { namespace = "quickshell:.*" }, ignore_alpha = 0.05 })
hl.layer_rule({ match = { namespace = "quickshell:.*" }, xray = false })
hl.layer_rule({ match = { namespace = "quickshell:quicksettings" }, blur = true })
hl.layer_rule({ match = { namespace = "quickshell:quicksettings" }, ignore_alpha = 0.05 })
hl.layer_rule({ match = { namespace = "quickshell:quicksettings" }, xray = false })
hl.layer_rule({ match = { namespace = "quickshell:statusbar" }, blur = true })
hl.layer_rule({ match = { namespace = "quickshell:statusbar" }, ignore_alpha = 0.05 })
hl.layer_rule({ match = { namespace = "quickshell:statusbar" }, xray = false })
hl.layer_rule({ match = { namespace = "quickshell:popup" }, blur = true })
hl.layer_rule({ match = { namespace = "quickshell:popup" }, ignore_alpha = 0.05 })
hl.layer_rule({ match = { namespace = "quickshell:popup" }, xray = false })
hl.layer_rule({ match = { namespace = "quickshell:dock" }, blur = true })
hl.layer_rule({ match = { namespace = "quickshell:dock" }, ignore_alpha = 0.05 })
hl.layer_rule({ match = { namespace = "quickshell:dock" }, xray = false })
hl.layer_rule({ match = { namespace = "quickshell:leftcenter" }, blur = true })
hl.layer_rule({ match = { namespace = "quickshell:leftcenter" }, ignore_alpha = 0.05 })
hl.layer_rule({ match = { namespace = "quickshell:leftcenter" }, xray = false })
hl.layer_rule({ match = { namespace = "quickshell:notifications" }, blur = true })
hl.layer_rule({ match = { namespace = "quickshell:notifications" }, ignore_alpha = 0.05 })
hl.layer_rule({ match = { namespace = "quickshell:notifications" }, xray = false })
hl.layer_rule({ match = { namespace = "quickshell:tasks" }, blur = true })
hl.layer_rule({ match = { namespace = "quickshell:tasks" }, ignore_alpha = 0.05 })
hl.layer_rule({ match = { namespace = "quickshell:tasks" }, xray = false })
hl.layer_rule({ match = { namespace = "quasar" }, blur = true })
hl.layer_rule({ match = { namespace = "quasar" }, ignore_alpha = 0.05 })
hl.layer_rule({ match = { namespace = "quasar" }, xray = false })
hl.layer_rule({ match = { namespace = "quickswitcher:overlay" }, blur = true })
hl.layer_rule({ match = { namespace = "quickswitcher:overlay" }, ignore_alpha = 0.05 })
hl.layer_rule({ match = { namespace = "quickswitcher:overlay" }, xray = false })

-- Quasar / Quasar Session Dialog
hl.window_rule({match = {class = "^org.quasar.SessionDialog$"}, float = true})
hl.window_rule({match = {class = "^org.quasar.SessionDialog$"}, center = true})
hl.window_rule({match = {class = "^org.quasar.SessionDialog$"}, pin = true})
hl.window_rule({match = {class = "^org.quasar.SessionDialog$"}, focus_on_activate = true})

-- Kurve Audio Visualizer floating window rules
hl.window_rule({match = {title = "^(Kurve Audio Visualizer)$"}, float = true})
hl.window_rule({match = {title = "^(Kurve Audio Visualizer)$"}, size = {340, 140}})
hl.window_rule({match = {title = "^(Kurve Audio Visualizer)$"}, no_blur = true})
hl.window_rule({match = {title = "^(Kurve Audio Visualizer)$"}, border_size = 0})

-- Quasar / Quasar Control Center (Settings)
hl.window_rule({match = {class = "^(org.quasar.Settings|quasar-control-center)$"}, float = true})
hl.window_rule({match = {class = "^(org.quasar.Settings|quasar-control-center)$"}, size = {1180, 780}})
hl.window_rule({match = {class = "^(org.quasar.Settings|quasar-control-center)$"}, center = true})
hl.window_rule({match = {class = "^(org.quasar.Settings|quasar-control-center)$"}, focus_on_activate = true})
-- Keeps the Control Center visible while it is being dragged around. It is the
-- only window forced to float, and Hyprland draws a fullscreen window above
-- every floating one -- so dragging it over a fullscreen app made it vanish
-- underneath (verified: with a fullscreen window on the same workspace the
-- settings window was not rendered at all). `pin` is the one rule that lifts a
-- window above fullscreen. Side effect: a pinned window is shown on every
-- workspace of the monitor. Delete this line to get the old behaviour back.
hl.window_rule({match = {class = "^(org.quasar.Settings|quasar-control-center)$"}, pin = true})

-- ─── Столы закреплены за мониторами ──────────────────────────────────────
--
-- Без этих правил Hyprland раздаёт столы сам, и раскладка меняется от
-- подключения к подключению: приложение открывается «на столе N» и
-- оказывается там, где N сейчас живёт. Отсюда и было «открывается не на том
-- экране».
--
-- Проверено на виртуальном мониторе: без правил новый экран немедленно
-- забирал себе свободный стол; с правилами — пропускает закреплённые и
-- берёт следующий свободный.
--
-- Стол, закреплённый за отсутствующим монитором, не пропадает: Hyprland
-- кладёт его на единственный оставшийся. Тоже проверено, поэтому с одним
-- ноутбуком всё работает как раньше.

-- Jujutsu Kaisen: Phantom Parade (Waydroid)
hl.window_rule({ match = { class = "^waydroid\\.com\\.bilibilihk\\.jujutsuphanpara\\.qooapp$" }, float = true })
hl.window_rule({ match = { class = "^waydroid\\.com\\.bilibilihk\\.jujutsuphanpara\\.qooapp$" }, size = { 1920, 1080 } })
hl.window_rule({ match = { class = "^waydroid\\.com\\.bilibilihk\\.jujutsuphanpara\\.qooapp$" }, center = true })

-- House of Shinobi (Waydroid)
hl.window_rule({ match = { class = "^waydroid\\.hos\\.apk$" }, float = true })
hl.window_rule({ match = { class = "^waydroid\\.hos\\.apk$" }, size = { 1920, 1080 } })
hl.window_rule({ match = { class = "^waydroid\\.hos\\.apk$" }, center = true })

-- Steam / Wine / Proton Games & Gamescope (Prevent breaking tiling layout)
hl.window_rule({ match = { class = "^steam_app_.*$" }, float = true })
hl.window_rule({ match = { class = "^steam_app_.*$" }, center = true })
hl.window_rule({ match = { class = "^steam_app_.*$" }, focus_on_activate = true })
hl.window_rule({ match = { class = "^steam_app_.*$" }, workspace = "1" })

-- Gamescope: native fullscreen container to cleanly render above Steam Big Picture Mode
hl.window_rule({ match = { class = "^gamescope$" }, fullscreen = true })
hl.window_rule({ match = { class = "^gamescope$" }, focus_on_activate = true })
hl.window_rule({ match = { class = "^gamescope$" }, workspace = "1" })
hl.window_rule({ match = { class = ".*\\.exe$" }, float = true })
hl.window_rule({ match = { title = ".*(NARUTO|Demon Slayer|JUMP FORCE|NSUNSC|JoJo|DRAGON BALL|FighterZ|ASBR).*" }, float = true })
hl.window_rule({ match = { title = ".*(NARUTO|Demon Slayer|JUMP FORCE|NSUNSC|JoJo|DRAGON BALL|FighterZ|ASBR).*" }, center = true })
hl.window_rule({ match = { title = ".*(NARUTO|Demon Slayer|JUMP FORCE|NSUNSC|JoJo|DRAGON BALL|FighterZ|ASBR).*" }, workspace = "1" })
hl.window_rule({ match = { class = "^gamescope$" }, float = false, fullscreen = true })

-- LoopPro / MacroLoop / TinyTask: Floating compact macro toolbar pinned above all fullscreen games (Roblox / Sober)
hl.window_rule({ match = { class = "^(org\\.looppro\\.LoopPro|looppro|org\\.macroloop\\.MacroLoop|macroloop|org\\.tinytask\\.TinyTask|tinytask)$" }, float = true })
hl.window_rule({ match = { class = "^(org\\.looppro\\.LoopPro|looppro|org\\.macroloop\\.MacroLoop|macroloop|org\\.tinytask\\.TinyTask|tinytask)$" }, pin = true })
hl.window_rule({ match = { class = "^(org\\.looppro\\.LoopPro|looppro|org\\.macroloop\\.MacroLoop|macroloop|org\\.tinytask\\.TinyTask|tinytask)$" }, size = { 324, 52 } })
hl.window_rule({ match = { class = "^(org\\.looppro\\.LoopPro|looppro|org\\.macroloop\\.MacroLoop|macroloop|org\\.tinytask\\.TinyTask|tinytask)$" }, move = { "(monitor_w - 360)", "60" } })

-- Zen Browser Drawer (docked to LeftCenter panel)
hl.window_rule({ match = { class = "^zen-drawer$" }, float = true })
hl.window_rule({ match = { class = "^zen-drawer$" }, pin = true })
hl.window_rule({ match = { class = "^zen-drawer$" }, size = { 700, 1044 } })
hl.window_rule({ match = { class = "^zen-drawer$" }, move = { "396", "32" } })
hl.window_rule({ match = { class = "^zen-drawer$" }, border_size = 0 })
hl.window_rule({ match = { class = "^zen-drawer$" }, no_initial_focus = true })
hl.window_rule({ match = { class = "^zen-drawer$" }, animation = "slide left" })

-- ChatGPT's floating XWayland pet uses a large transparent surface.
-- Blurring that surface obscures the entire desktop; allow activation for its input.
hl.window_rule({ name = "chatgpt-pet-floating", match = { class = "^Chatgpt$", float = true, xwayland = true }, no_blur = true, pin = true, focus_on_activate = true })

-- GeForce NOW desktop client (XWayland CEF): skip heavy blur/shadow passes
hl.window_rule({ name = "geforcenow-perf", match = { class = "^GeForceNOW$" }, no_blur = true, no_shadow = true })

-- Quasar Glass Browser (Rust + GTK4 + WebKitGTK 6.0): Apple Liquid Glass blur & rounding
hl.window_rule({ name = "quasar-browser-glass", match = { class = "^org\\.quasar\\.Browser$" }, rounding = 20, border_size = 1 })
