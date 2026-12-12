# Original User Request

## 2026-09-02T15:34:49Z

Implement complete, production-grade functionality across all 8 modules in the Personalization category of Quasar Control Center, replacing all mock stubs with live system backends (Hyprland decoration/animation IPC, fontconfig, XDG icon/cursor themes, wallpaper daemon/swww, matugen dynamic colors, and hyprlock configuration) along with automated tests and adversarial validation.

Working directory: /home/example/quasar-control-center
Integrity mode: development

## Requirements

### R1. Themes & Bundles Engine (ThemesPage.qml + ThemeManager)
- Complete theme preset management (apply preset, save custom user presets, bundle switching).
- Automatic light/dark mode scheduling (manual, sunrise/sunset via coordinates or timedatectl).
- Synchronize theme application across Quasar Control Center, Quickshell shell widgets, Kitty terminal colors, GTK3/4 themes (gsettings), and Qt style configurations.

### R2. Wallpaper Management & Live Gallery (WallpaperPage.qml + WallpaperModel)
- Real-time wallpaper gallery scanner (~/Pictures/Wallpapers, /usr/share/backgrounds, custom folders) with asynchronous thumbnail caching.
- Per-monitor wallpaper assignment, dynamic slideshow timer (configurable intervals, shuffle/sequential modes), and live execution via swww / hyprpaper.

### R3. Dynamic Colors & Accent Engine (ColorsPage.qml + ColorPaletteModel)
- Dynamic Material You / Quasar accent palette extraction from the active wallpaper (using matugen or built-in color quantization).
- Accent style and contrast mode selector (Standard, High Contrast, Vibrant, Muted, Custom Hex color).
- Immediate system propagation to CSS variables, Qt palette, and desktop shell accent tokens.

### R4. Fonts & Typography Management (FontsPage.qml + FontConfigModel)
- Full system font discovery and enumeration via fontconfig (FcFontList): Interface UI font, Document font, and Monospace terminal font.
- Font size adjustments and UI scaling slider with live interactive preview and persistent updates to ~/.config/fontconfig/fonts.conf, gsettings org.gnome.desktop.interface, and Hyprland config.

### R5. Icons & Cursors Engine (CursorsPage.qml + IconThemeModel)
- Scan, enumerate, and display installed icon themes and cursor themes from /usr/share/icons and ~/.local/share/icons.
- Cursor size selector (24, 32, 48, 64) with live interactive hover previews and immediate activation via hyprctl setcursor <theme> <size>, XCURSOR_SIZE, and gsettings.

### R6. Shell Surfaces & Layout Controls (ShellSurfacesPage.qml + ShellConfigModel)
- Layout configurator for Quasar Quickshell surfaces: Top bar layout (compact, floating pill, full-width edge-to-edge), Dock autohide and size, OSD location, and notification toast anchor positions.
- Live IPC synchronization with running Quickshell daemon (qs -c quasar ipc call ...) and persistent storage in ~/.config/quasar/settings.json.

### R7. Effects, Blur & Window Animations (EffectsPage.qml + HyprlandEffectsModel)
- Real-time control of Hyprland compositor rendering: window corner rounding radius, active/inactive blur radius and passes, drop shadow geometry/color, window active border gradient, and animation curve/speed presets.
- Direct live injection into running Hyprland via IPC (hyprctl keyword decoration:... and hyprctl keyword animations:...) and atomic persistent configuration updating.

### R8. Lock Screen Configuration (LockScreenPage.qml + HyprlockConfigModel)
- Real-time configurator for hyprlock: background mode (current wallpaper, blurred desktop snapshot, solid color), blur intensity/passes, clock font and layout style, PAM auth message styling, and fingerprint indicator toggle.
- Generate valid, clean ~/.config/hypr/hyprlock.conf with a live mock preview surface in Quasar Control Center.

## Acceptance Criteria

### Compilation & Architecture
- [ ] Quasar Control Center compiles cleanly with cmake --build build -j$(nproc) with zero warnings/errors under C++20 / Qt6.
- [ ] All 8 QML pages under src/app/qml/pages/ bind to live C++ singleton or context models registered in quasar_core. Zero mock arrays remaining.

### Verification & Testing
- [ ] Programmatic automated test suite (e.g. ctest / QtTest) verifying model property updates, JSON configuration persistence, and external process invocations.
- [ ] Every toggle, slider, and combobox writes to persistent configuration and immediately triggers the corresponding live desktop action without desktop reload.
- [ ] Adversarial code review ensuring zero shell injection vulnerabilities (QProcess arguments sanitized without raw bash string concatenation), proper memory management, and graceful error handling when external tools (matugen, swww, hyprlock) are not yet installed.
