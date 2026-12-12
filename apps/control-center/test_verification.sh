#!/usr/bin/env bash
set -e

echo "=== 1. Checking Binary and Libraries ==="
command -v quasar-control-center
echo "Binary found: $(which quasar-control-center)"

echo "=== 2. Testing hyprsunset integration ==="
hyprsunset -t 4500 &
H_PID=$!
sleep 1
hyprctl hyprsunset temperature 3500
sleep 0.5
hyprctl hyprsunset identity
kill -9 $H_PID 2>/dev/null || true
echo "hyprsunset test: PASSED"

echo "=== 3. Testing MonitorModel and hyprctl eval monitor ==="
hyprctl eval "hl.monitor({ output = 'eDP-1', mode = '1920x1080@60.00', position = '0x0', scale = 1 })"
hyprctl eval "hl.config({ misc = { vrr = 0 } })"
echo "Hyprland monitor eval: PASSED"

echo "=== 4. Starting quasar-control-center and verifying all deep link pages ==="
killall -9 quasar-control-center 2>/dev/null || true
nohup quasar-control-center >/tmp/gcc-fulltest.log 2>&1 &
sleep 2

PAGES=(
  "home"
  "system"
  "system/display"
  "system/sound"
  "system/notifications"
  "system/power"
  "system/storage"
  "system/datetime"
  "system/about"
  "personalization"
  "personalization/themes"
  "personalization/wallpaper"
  "personalization/colors"
  "personalization/fonts"
  "personalization/cursors"
  "personalization/shell"
  "personalization/effects"
  "personalization/lockscreen"
  "accessibility"
)

for p in "${PAGES[@]}"; do
  echo "Testing page: quasar-settings://$p"
  quasar-control-center "quasar-settings://$p"
  sleep 0.3
done

echo "=== 5. Checking runtime log for QML errors ==="
if grep -i "ReferenceError" /tmp/gcc-fulltest.log; then
  echo "Found ReferenceError in logs!"
  exit 1
fi
if grep -i "TypeError" /tmp/gcc-fulltest.log; then
  echo "Found TypeError in logs!"
  exit 1
fi

echo "=== 6. Capturing Display Page Screenshot ==="
quasar-control-center "quasar-settings://system/display"
sleep 1
grim /tmp/gcc-verified-final.png && cp /tmp/gcc-verified-final.png ${HOME}/.gemini/antigravity/brain/1ae1efc1-9b2e-4c70-a88f-c03c57a969e3/gcc-verified-final.png

echo "ALL VERIFICATION TESTS PASSED SUCCESSFULLY!"
