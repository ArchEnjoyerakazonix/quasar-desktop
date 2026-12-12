#!/usr/bin/env bash
# JARVIS Automatic Google Drive 5TB Mount Script
MOUNT_DIR="${HOME}/GoogleDrive"
REMOTE="gdrive:"

mkdir -p "$MOUNT_DIR"

if pgrep -f "rclone mount gdrive:" > /dev/null; then
    echo "[JARVIS]: Google Drive already mounted at $MOUNT_DIR"
    exit 0
fi

echo "[JARVIS]: Mounting Google Drive 5TB to $MOUNT_DIR..."
rclone mount "$REMOTE" "$MOUNT_DIR" \
    --vfs-cache-mode full \
    --vfs-read-chunk-size 64M \
    --vfs-cache-max-size 20G \
    --daemon

echo "[JARVIS]: Google Drive 5TB successfully mounted!"
