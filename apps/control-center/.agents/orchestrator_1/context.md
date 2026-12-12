# Shared Context & Technical Directives

## Workspace
- Root: `/home/example/quasar-control-center`
- Orchestrator Directory: `/home/example/quasar-control-center/.agents/orchestrator_1`

## Key Directives
- **Architecture**: Modern Qt6 / C++20, modular `quasar_core` library linked to main executable.
- **IPC & Backends**:
  - Hyprland IPC socket (`/tmp/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket.sock` or `hyprctl`)
  - `swww` wallpaper daemon with smooth transitions
  - `matugen` for Material You / dynamic accent generation
  - `fontconfig` (`FcFontList`, `fc-list`, `fonts.conf`)
  - XDG icon and cursor theme specifications (`~/.local/share/icons`, `/usr/share/icons`, `index.theme`)
  - `hyprlock.conf` AST/lexer/generator
- **Security & Robustness**:
  - Strict parameterization in `QProcess` (no raw string command execution via `/bin/sh` or bash concatenation).
  - Validation and sandboxing of user paths.
  - Safe fallbacks when external utilities are missing.
  - Unit tests using QtTest / ctest verifying persistence, IPC formatting, and state mutations.
