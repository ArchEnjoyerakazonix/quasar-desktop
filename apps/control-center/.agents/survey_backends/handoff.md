# Handoff Report — survey_backends

## 1. Observation
- **System Environment**:
  - OS: Arch Linux (Kernel 6.18+ / x86_64)
  - Compositor: Hyprland 0.56.2 (`/usr/bin/hyprctl`)
  - Runtime socket: `/run/user/1000/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket.sock` (confirmed active; direct UNIX socket connection returns `{"option": "general:border_size", "int": 1, "set": true}`)
  - Wallpaper daemon: `swww` / `awww 0.12.1` (`/usr/local/bin/swww` & `/usr/local/bin/swww-daemon`)
  - Material You generator: `matugen` 4.2.0 (`/usr/bin/matugen`)
  - Fontconfig: fontconfig 2.18.3 (`/usr/bin/fc-list`, headers in `/usr/include/fontconfig/fontconfig.h`, `libfontconfig.so`)
  - Screen locker: Hyprlock v0.9.6 (`/usr/bin/hyprlock`, config at `~/.config/hypr/hyprlock.conf`)
  - Shell: Quickshell 0.3.1 (`~/.config/quickshell/quasar/`) and Waybar v0.15.0 (`~/.config/waybar/`)
- **CLI Behavior & Quirks**:
  - `matugen image <path>` defaults to an interactive color prompt unless `--source-color-index 0` is supplied; running without it hangs child processes. With `--dry-run -j hex -m dark --source-color-index 0`, it emits clean, valid JSON with full Material You color token dictionaries.
  - `swww img` supports `--outputs`, `--transition-type`, `--transition-duration`, `--transition-fps`, `--resize`, and `--fill-color`.
  - `hyprctl setcursor <theme> <size>` successfully updates the compositor cursor live with zero restart.
  - Hyprland socket IPC accepts `j/getoption <key>` and `keyword <key> <val>` or `[[BATCH]]`.
  - Font discovery can be performed directly via Qt6 `QFontDatabase::families()` and `QFontDatabase::isMonospace()`, or `fc-list`.
  - Icon/Cursor themes: scanned across `/usr/share/icons`, `~/.local/share/icons`, `~/.icons`, distinguished by `cursors/` subdirectory and parsed `index.theme`.
- **Existing Codebase Vulnerabilities**:
  - `src/core/SystemInfo.cpp:399` contains raw shell invocation: `QProcess::startDetached(QStringLiteral("sh"), { QStringLiteral("-c"), terminalCmd });` which violates the zero-shell-injection mandate.
  - `src/core/SystemInfo.cpp:462, 467` uses synchronous blocking `QProcess::execute(...)` on the main GUI thread.

## 2. Logic Chain
1. **Hyprland IPC**: Because Hyprland exposes a high-speed UNIX domain socket at `$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket.sock`, direct socket transmission of keyword updates eliminates process fork overhead, enabling 60 Hz smooth slider adjustments for blur, rounding, gaps, opacity, and borders.
2. **Wallpaper Pipeline**: Because `swww` operates as a client-daemon architecture over `$XDG_RUNTIME_DIR/${WAYLAND_DISPLAY}-awww-daemon.sock`, Quasar must verify daemon health before issuing `swww img`, auto-spawning `swww-daemon` if inactive, and falling back gracefully if `swww` is not installed.
3. **Dynamic Palette Pipeline**: Because `matugen` requires `--source-color-index 0` to prevent stdin blocking, passing `--dry-run -j hex -m <mode> --source-color-index 0` yields instantaneous JSON tokens that can directly update Quasar's `Theme.qml` singleton and `~/.config/quasar/colors.json`.
4. **Fontconfig Pipeline**: Combining `QFontDatabase` for instant in-process UI family enumeration with atomic XML writes to `~/.config/fontconfig/fonts.conf` guarantees system-wide font aliasing and subpixel antialiasing persistence.
5. **Cursor & Icon Pipeline**: Scanning XDG icon directories and checking for `cursors/` accurately partitions icon themes from cursor themes. Invoking `hyprctl setcursor` updates the live compositor cursor while writing `~/.icons/default/index.theme` and GTK `settings.ini` persists the selection.
6. **Security Hardening**: Enforcing discrete `QStringList` arguments across all `QProcess` calls eliminates shell injection attack vectors, while offloading external invocations to worker threads preserves 60 FPS UI fluidity.

## 3. Caveats
- If running Quasar Control Center inside a nested Wayland session or headless container without an active `HYPRLAND_INSTANCE_SIGNATURE`, Hyprland live IPC must be safely skipped, falling back to writing `~/.config/hypr/quasar-generated.conf`.
- Multi-monitor setups with mixed fractional scaling may require explicit `--outputs` designations in `swww` and per-monitor Hyprland keyword rules.

## 4. Conclusion
All system backend integrations, IPC protocols, and CLI utilities for all 8 Personalization modules have been verified and documented in `survey_backends_report.md`. The design is fully viable, secure, and ready for immediate C++ model implementation.

## 5. Verification Method
1. **Hyprland IPC**:
   ```bash
   python3 -c "import socket, os; s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM); s.connect(f'/run/user/1000/hypr/{os.environ[\"HYPRLAND_INSTANCE_SIGNATURE\"]}/.socket.sock'); s.sendall(b'j/getoption general:border_size'); print(s.recv(1024).decode())"
   ```
2. **Matugen Non-Blocking JSON**:
   ```bash
   matugen color hex "#7CD9A2" --dry-run -j hex -m dark | jq '.colors.primary'
   ```
3. **Report Review**:
   Inspect `/home/example/quasar-control-center/.agents/survey_backends/survey_backends_report.md`.
