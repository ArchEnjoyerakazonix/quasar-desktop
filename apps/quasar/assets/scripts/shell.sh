#!/usr/bin/env bash
#
# shell.sh — Quasar pipe action: drive the Quickshell desktop shell.
#
# The shell owns things no launcher can reach on its own -- the lock screen, the
# quick settings panel, the overview, its own reload -- and exposes them over
# its IPC socket. This puts them in the same place everything else is typed.
#
# With no argument it prints the menu; with a row's info payload it runs that
# one command and prints nothing, which closes the launcher.

set -uo pipefail

CONFIG="${QS_CONFIG:-quasar}"

run() {
    qs -c "$CONFIG" ipc call "$@" >/dev/null 2>&1
}

if [ "$#" -ge 1 ] && [ -n "${1:-}" ]; then
    case "$1" in
        lock)       run lock lock || hyprlock & ;;
        panel)      run quicksettings toggle ;;
        overview)   run overview toggle ;;
        # The real settings application, not the shell's own small panel.
        settings)   if [ -x "$HOME/.local/bin/quasar-control-center" ]; then
                        setsid -f "$HOME/.local/bin/quasar-control-center" >/dev/null 2>&1
                    else
                        setsid -f quasar-control-center >/dev/null 2>&1
                    fi ;;
        panelSettings) run settings open ;;
        reload)     qs -c "$CONFIG" kill >/dev/null 2>&1
                    setsid -f qs -c "$CONFIG" >/dev/null 2>&1 ;;
    esac
    exit 0
fi

# Only worth offering while the shell is actually up.
pgrep -x qs >/dev/null 2>&1 || exit 0

row() {
    printf '%s\0icon\x1f%s\x1finfo\x1f%s\x1fcomment\x1f%s\n' "$1" "$2" "$3" "$4"
}

row "Lock session"      system-lock-screen        lock     "Lock the screen now"
row "Quick settings"    preferences-system        panel    "Toggle the control centre panel"
row "Overview"          view-grid                 overview "Toggle the workspace overview"
row "Settings"          preferences-desktop       settings      "Open the settings application"
row "Reload the shell"  view-refresh              reload   "Restart Quickshell in place"
