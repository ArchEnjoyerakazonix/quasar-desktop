-- Machine-specific display rules belong in monitors.lua.
hl.config({
    ecosystem = {
        no_update_news = true,
        no_donation_nag = true,
    },
    input = {
        kb_layout  = "us,ru",
        kb_variant = ",",
        kb_options = "grp:alt_shift_toggle",
    },
    general = {
        border_size = 0,
        col = {
            active_border = "rgba(00000000)",
            inactive_border = "rgba(00000000)",
        },
    },
    decoration = {
        rounding = 10,
        active_opacity = 1.0,
        inactive_opacity = 1.0,
        blur = {
            enabled = true,
            size = 10,
            passes = 3,
            -- Blur scatters light but does not absorb it: at brightness 1.0 the
            -- wallpaper stays exactly as bright behind a window as beside it,
            -- which reads as film over a picture rather than glass. Real frosted
            -- glass is darker than what is behind it.
            brightness = 0.75,
            contrast = 1.15,
            vibrancy = 0.25,
            noise = 0.02,
            ignore_opacity = true,
            popups = true,
            popups_ignorealpha = 0.05,
            xray = false,
        },
        -- Rich, physical drop shadow for floating and tiled transparent windows
        shadow = {
            enabled = true,
            range = 35,
            render_power = 3,
            color = "rgba(000000b3)",
            color_inactive = "rgba(00000055)",
            offset = { 0, 5 },
        },
    },
})

-- Hyprdots animations & curves
hl.curve("wind", { type = "bezier", points = { { 0.05, 0.9 }, { 0.1, 1.05 } } })
hl.curve("winIn", { type = "bezier", points = { { 0.1, 1.1 }, { 0.1, 1.1 } } })
hl.curve("winOut", { type = "bezier", points = { { 0.3, -0.3 }, { 0, 1 } } })
hl.curve("liner", { type = "bezier", points = { { 1, 1 }, { 1, 1 } } })

hl.animation({ leaf = "windows", enabled = true, speed = 6, bezier = "wind", style = "slide" })
hl.animation({ leaf = "windowsIn", enabled = true, speed = 6, bezier = "winIn", style = "slide" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 5, bezier = "winOut", style = "slide" })
hl.animation({ leaf = "windowsMove", enabled = true, speed = 5, bezier = "wind", style = "slide" })
hl.animation({ leaf = "border", enabled = true, speed = 1, bezier = "liner" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 5, bezier = "wind" })
