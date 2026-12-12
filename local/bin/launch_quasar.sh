#!/usr/bin/env bash
# Debounce: prevent rapid double-toggle if key repeats or double-triggered
LOCK="/tmp/quasar_launch.lock"
NOW=$(date +%s%3N)
if [ -f "$LOCK" ]; then
    LAST=$(cat "$LOCK" 2>/dev/null || echo 0)
    DIFF=$(( NOW - LAST ))
    if [ "$DIFF" -ge 0 ] && [ "$DIFF" -lt 350 ]; then
        exit 0
    fi
fi
echo "$NOW" > "$LOCK"

# Disarm overview in quickshell in background
qs -c quasar ipc call overview disarm 2>/dev/null &

# Toggle Quasar launcher
${HOME}/.local/bin/quasar --toggle
