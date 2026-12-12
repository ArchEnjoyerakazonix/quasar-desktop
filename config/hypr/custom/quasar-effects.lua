-- Quasar Control Center — generated effects config
-- Do not edit manually; changes will be overwritten.

hl.config({
    decoration = {
        rounding = 12,
        active_opacity = 1.00,
        inactive_opacity = 0.94,
        blur = {
            enabled = true,
            passes = 3,
            size = 8,
            popups = true,
            ignore_opacity = true,
        },
    },
    general = {
        gaps_in = 6,
        gaps_out = 12,
    },
})

hl.curve("gfCustom", { type = "bezier", points = { { 0.1, 0.9 }, { 0.2, 1.0 } } })
hl.animation({ leaf = "windows", enabled = true, speed = 6.5, bezier = "gfCustom" })
hl.animation({ leaf = "windowsIn", enabled = true, speed = 6.5, bezier = "gfCustom", style = "popin 90%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 6.0, bezier = "gfCustom", style = "popin 90%" })
hl.animation({ leaf = "windowsMove", enabled = false })
hl.animation({ leaf = "workspaces", enabled = true, speed = 6.5, bezier = "gfCustom", style = "slide" })
