# Dispatch Assignment: survey_backends

## 2026-09-02T15:36:21Z
Received mission:
Investigate all system backend integrations, CLI tools, protocols, and security requirements needed for all 8 Personalization modules:
1. Hyprland IPC socket / hyprctl (for live decoration, animation, blur, shadow, border changes without reload; socket path /tmp/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket.sock vs CLI calls).
2. Wallpaper daemon: swww CLI commands (`swww img ...`, daemon status check, transition options, fallback when swww is absent).
3. Dynamic colors: matugen CLI arguments, color palette extraction, pywal/material theme formats, QML theme token updates.
4. Fontconfig: font discovery via fontconfig C API / `fc-list`, font families, monospace, serif, sans-serif detection, writing user font config (`~/.config/fontconfig/fonts.conf`).
5. XDG Icon and Cursor themes: scanning `/usr/share/icons`, `~/.local/share/icons`, `~/.icons`, parsing `index.theme`, cursor sizes, live cursor application (`hyprctl setcursor`, `XCURSOR_THEME`, `XCURSOR_SIZE`).
6. Shell surface controls: Quickshell / Waybar / shell config JSON/CSS integration, layout options, monitor assignments.
7. Lock screen: `hyprlock.conf` structure, backgrounds, labels, input fields, shapes, live preview rendering.
8. Security & Robustness: QProcess argument list safety (ZERO shell injection, NO /bin/sh string concatenation), graceful degradation when utilities (swww, matugen, hyprlock) are not installed, proper config persistence under `~/.config/quasar/`.

Output:
Write full findings to /home/example/quasar-control-center/.agents/survey_backends/survey_backends_report.md
and provide summary with handoff.md in working directory.
Notify parent when done.
