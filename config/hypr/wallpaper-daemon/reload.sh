#!/bin/bash
BIN_DIR=/tmp
SRC=$HOME/.config/hypr/scripts-c
hyprDir=$HOME/.config/hypr # hypr directory

# Kill existing hyprpaper and auto.sh to prevent memory leak
killall hyprpaper 2>/dev/null
pkill -f "wallpaper-loop" 2>/dev/null

nohup hyprpaper > /dev/null 2>&1 &

sleep 1 # Give hyprpaper a moment to start

BIN_PATH=$HOME/.config/hypr/wallpaper-daemon/wallpaper-loop
if [ ! -f "$BIN_PATH" ]; then
    gcc "$HOME/.config/hypr/wallpaper-daemon/wallpaper-loop.c" -o "$BIN_PATH" 2>/dev/null
fi

pkill -f "wallpaper-loop" 2>/dev/null
nohup "$BIN_PATH" > /dev/null 2>&1 &
disown
