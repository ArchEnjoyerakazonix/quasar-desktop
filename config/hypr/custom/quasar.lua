-- Quasar Control Center hook
-- This file is sourced by hyprland.lua and conditionally loads
-- the auto-generated effects config from quasar-control-center.

local effects_path = os.getenv("HOME") .. "/.config/hypr/custom/quasar-effects.lua"
local f = io.open(effects_path, "r")
if f then
    f:close()
    local ok, err = pcall(dofile, effects_path)
    if not ok then
        print("[quasar] Failed to load effects: " .. tostring(err))
    end
end

local gestures_path = os.getenv("HOME") .. "/.config/hypr/custom/quasar-gestures.lua"
local fg = io.open(gestures_path, "r")
if fg then
    fg:close()
    local ok, err = pcall(dofile, gestures_path)
    if not ok then
        print("[quasar] Failed to load gestures: " .. tostring(err))
    end
end

-- Aurora Glass bar: tighter gap between the top bar and tiled windows.
-- Per-side gaps_out (top only); the rest keep the Control Center values.
hl.config({
    general = {
        gaps_out = { top = 4, right = 12, bottom = 12, left = 12 },
    },
})

-- Added by Quasar Control Center: loads the settings it owns.
-- Delete this block to opt out.
local generated_path = os.getenv("HOME") .. "/.config/hypr/custom/quasar-generated.lua"
local generated = io.open(generated_path, "r")
if generated then
    generated:close()
    local ok, err = pcall(dofile, generated_path)
    if not ok then
        print("[quasar] Failed to load generated config: " .. tostring(err))
    end
end
