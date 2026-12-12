#!/usr/bin/env bash
set -u

log_dir="$HOME/.local/state/quasar"
mkdir -p "$log_dir"
log_file="$log_dir/upgrade.log"

echo "=== System Update started at $(date) ===" > "$log_file"

# Remove stale pacman lock if pacman/yay is not running
if [ -f /var/lib/pacman/db.lck ]; then
    if ! pgrep -x "pacman" >/dev/null 2>&1 && ! pgrep -x "yay" >/dev/null 2>&1; then
        echo "[+] Removing stale /var/lib/pacman/db.lck" >> "$log_file"
        sudo rm -f /var/lib/pacman/db.lck
    fi
fi

# Run non-interactive upgrade with yay
# Using overwrite to prevent file conflicts from blocking unattended upgrades
yay -Syu --noconfirm --needed --overwrite "*" \
    --diffmenu=false \
    --cleanmenu=false \
    --editmenu=false \
    --answerdiff=None \
    --answerclean=None \
    --answeredit=None >> "$log_file" 2>&1
status=$?

if [ $status -eq 0 ]; then
    echo "=== System Update completed successfully at $(date) ===" >> "$log_file"
    if command -v notify-send >/dev/null 2>&1; then
        notify-send -a "Quasar System" "System Updated" "All packages were successfully updated." -i system-software-update
    fi
else
    echo "=== System Update failed with exit code $status at $(date) ===" >> "$log_file"
    if command -v notify-send >/dev/null 2>&1; then
        notify-send -a "Quasar System" "Update Failed" "Update exited with code $status. Check ~/.local/state/quasar/upgrade.log" -i dialog-error
    fi
fi

exit $status
