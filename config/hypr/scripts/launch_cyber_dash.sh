#!/bin/bash
# Cyber Dashboard Launcher (Top 100% width, Bottom 3 equal columns)

# 1. Launch top main terminal (fastfetch)
kitty --name cyber_dash_top &
sleep 0.35

# 2. Launch 2nd window (cava)
kitty --name cyber_dash_cava -e cava &
sleep 0.35

# 3. Move cava DOWN so fastfetch takes 100% top width
hyprctl dispatch 'hl.dsp.window.move({ direction = "d" })' 2>/dev/null || true
sleep 0.2

# 4. Explicitly focus fastfetch top window and force move UP
hyprctl dispatch 'hl.dsp.focus({ title = "cyber_dash_top" })' 2>/dev/null || true
hyprctl dispatch 'hl.dsp.window.move({ direction = "u" })' 2>/dev/null || true
sleep 0.2

# 5. Re-focus bottom window
hyprctl dispatch 'hl.dsp.focus({ title = "cava" })' 2>/dev/null || true
sleep 0.2

# 6. Launch 3rd window (cbonsai) on bottom
kitty --name cyber_dash_bonsai -e cbonsai -l -i -w 2 &
sleep 0.35

# 7. Launch 4th window (cmatrix) on bottom right
kitty --name cyber_dash_matrix -e cmatrix -b -C cyan &
