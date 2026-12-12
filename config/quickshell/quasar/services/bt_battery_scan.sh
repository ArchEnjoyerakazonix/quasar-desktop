#!/usr/bin/env bash
# Quick and reliable Bluetooth battery scanner for Quasar

# 1. Query connected devices from bluetoothctl
if command -v bluetoothctl >/dev/null 2>&1; then
    while read -r _ mac _; do
        [ -n "$mac" ] || continue
        pct=$(bluetoothctl info "$mac" 2>/dev/null | awk -F '[()]' '/Battery Percentage/{print $2; exit}')
        if [ -n "$pct" ]; then
            echo "${mac^^}=$pct"
        fi
    done < <(bluetoothctl devices Connected 2>/dev/null)
fi

# 2. Query UPower devices (covers audio headsets/earphones reporting via UPower)
if command -v upower >/dev/null 2>&1; then
    for dev in $(upower -e 2>/dev/null | grep -E 'dev_[0-9A-Fa-f_]+'); do
        native=$(upower -i "$dev" 2>/dev/null | awk '/native-path:/{print $2}')
        pct=$(upower -i "$dev" 2>/dev/null | awk '/percentage:/{gsub("%",""); print int($2)}')
        mac=$(echo "$native" | grep -o -E "dev_[0-9A-Fa-f_]+" | sed 's/dev_//; s/_/:/g')
        if [ -n "$mac" ] && [ -n "$pct" ]; then
            echo "${mac^^}=$pct"
        fi
    done
fi

# 3. Check /sys/class/power_supply (for HID devices mapped to sysfs)
for f in /sys/class/power_supply/*/capacity; do
    [ -f "$f" ] || continue
    dir=$(dirname "$f")
    name=$(basename "$dir")
    cap=$(cat "$f" 2>/dev/null || true)
    [ -n "$cap" ] || continue

    mac=$(echo "$name" | grep -o -E "([0-9a-fA-F]{2}:){5}[0-9a-fA-F]{2}" || true)
    if [ -z "$mac" ]; then
        cand=$(echo "$name" | grep -o -E "([0-9a-fA-F]{2}o){5}[0-9a-fA-F]{2}" || true)
        [ -n "$cand" ] && mac="${cand//o/:}"
    fi

    if [ -n "$mac" ]; then
        echo "${mac^^}=$cap"
    fi
done

exit 0
