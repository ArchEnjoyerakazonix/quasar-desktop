-- Quasar Control Center — generated gestures config
-- Do not edit manually; changes will be overwritten.

hl.config({
    gestures = {
        workspace_swipe_distance = 300,
        workspace_swipe_invert = false,
    },
})

hl.gesture({
    fingers = 3,
    direction = "horizontal",
    action = "workspace",
})
hl.gesture({
    fingers = 3,
    direction = "pinchin",
    action = function()
        hl.dispatch(hl.dsp.global("quickshell:overviewWorkspacesToggle"))
    end,
})
hl.gesture({
    fingers = 4,
    direction = "pinchin",
    action = function()
        hl.dispatch(hl.dsp.global("quickshell:overviewWorkspacesToggle"))
    end,
})
