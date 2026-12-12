# System Backend & IPC Architecture Report
**Quasar Control Center — Personalization Subsystem**
*Author: survey_backends Explorer*
*Date: 2026-09-02*

---

## Executive Summary

This report establishes the comprehensive system backend, IPC protocol, CLI interface, and security architecture required to implement full, production-grade functionality across all 8 Personalization modules in Quasar Control Center.

All 8 modules have been empirically surveyed on the live Arch Linux / Hyprland 0.56.2 environment. The findings provide concrete, implementation-ready specifications for C++ models, backend adapters, file formats, process executions, and QML bindings.

---

## 1. Hyprland IPC Socket & hyprctl Integration (Module 1 & Effects)

### 1.1 Socket Architecture & Paths
Hyprland provides two UNIX domain sockets in the runtime directory:
- **Command Socket (`.socket.sock`)**: Request-response channel for querying options and dynamically setting keywords.
- **Event Socket (`.socket2.sock`)**: Broadcast stream emitting compositor events (workspace changes, active window, monitor changes).

**Socket Path Resolution Order:**
1. `$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket.sock` (standard in Hyprland 0.56+)
2. `/tmp/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket.sock` (legacy fallback)

**Environment Variable:**
`HYPRLAND_INSTANCE_SIGNATURE` must be set and non-empty. If absent, the application is running outside Hyprland; backend must operate in offline/mock configuration mode.

### 1.2 Protocol Wire Format
- **Connection**: AF_UNIX Stream Socket (`QLocalSocket` or POSIX `socket`).
- **Commands**:
  - `j/getoption <option>` — Returns JSON describing option value and type:
    ```json
    {"option": "decoration:rounding", "int": 10, "set": true}
    ```
  - `keyword <option> <value>` — Live updates a configuration keyword in-memory without reloading config.
  - `[[BATCH]] cmd1 ; cmd2 ; cmd3` — Executes multiple commands in a single round-trip.
- **Performance Advantage**:
  - Direct socket writes avoid `fork()`/`exec()` overhead of `hyprctl`. Slider drags can stream live keyword updates at 60 Hz with sub-millisecond latency.

### 1.3 Target Keyword Mapping
| Personalization Setting | Hyprland Config Keyword | Value Format / Type |
|---|---|---|
| Corner Rounding | `decoration:rounding` | integer (e.g. `12`) |
| Inner Window Gaps | `general:gaps_in` | integer (e.g. `6`) |
| Outer Screen Gaps | `general:gaps_out` | integer (e.g. `12`) |
| Border Size | `general:border_size` | integer (e.g. `2`) |
| Active Border Color | `general:col.active_border` | `rgba(rrggbbaa)` (e.g. `rgba(7cd9a2ff)`) |
| Inactive Border Color | `general:col.inactive_border` | `rgba(rrggbbaa)` (e.g. `rgba(39423dff)`) |
| Tiling Layout | `general:layout` | string (`dwindle` or `master`) |
| Active Window Opacity | `decoration:active_opacity` | float (`0.4` - `1.0`) |
| Inactive Window Opacity | `decoration:inactive_opacity` | float (`0.4` - `1.0`) |
| Kawase Blur Toggle | `decoration:blur:enabled` | boolean (`true` / `false`) |
| Blur Size | `decoration:blur:size` | integer (`1` - `24`) |
| Blur Passes | `decoration:blur:passes` | integer (`1` - `6`) |
| Shadows Toggle | `decoration:shadow:enabled` | boolean (`true` / `false`) |
| Shadow Range | `decoration:shadow:range` | integer (`0` - `60`) |
| Shadow Render Power | `decoration:shadow:render_power` | integer (`1` - `4`, default `3`) |
| Shadow Color | `decoration:shadow:color` | `rgba(rrggbbaa)` |
| Animations Toggle | `animations:enabled` | boolean (`true` / `false`) |
| Animation Curves | `bezier` / `animation` | bezier curves & speed formulas |

### 1.4 Dual-Tier Persistence Strategy
1. **Live Fast-Path**: Direct IPC keyword socket transmission (debounced at 30-50 ms for continuous sliders).
2. **Persistent Fragment**: Atomic write to `~/.config/hypr/quasar-generated.conf` via `QSaveFile` (debounced at 400 ms via `SettingsStore::persisted`).
3. **Hyprland Conf Opt-In**: User's `~/.config/hypr/hyprland.conf` includes:
   ```ini
   source = ~/.config/hypr/quasar-generated.conf
   ```

---

## 2. Wallpaper Daemon Backend: swww (Module 2)

### 2.1 Tool Capabilities & Version
- Installed binary: `/usr/local/bin/swww` (version `awww 0.12.1` / `swww`)
- Daemon binary: `/usr/local/bin/swww-daemon`

### 2.2 CLI Execution Protocol
```bash
swww img <IMAGE_PATH> \
  --outputs <OUTPUT_NAME> \
  --transition-type <TRANSITION> \
  --transition-duration <SECONDS> \
  --transition-fps 60 \
  --resize <crop|fit|stretch|no> \
  --crop-gravity center
```

### 2.3 Transition Types Supported
- `none` (instant switch)
- `simple` (standard crossfade)
- `fade` (bezier-controlled crossfade)
- `wipe` (linear wipe with `--transition-angle`)
- `wave` (wavy wipe)
- `grow` (expanding circle with `--transition-pos`)
- `outer` (shrinking circle)
- `center` (center-out expand)
- `any` / `random`

### 2.4 Daemon Lifecycle & Fallback Matrix
1. **Daemon Check**: Check if socket `$XDG_RUNTIME_DIR/${WAYLAND_DISPLAY}-awww-daemon.sock` exists, or run `swww query`.
2. **Auto-Spawn**: If query fails (exit code != 0), invoke `QProcess::startDetached("swww-daemon")`, wait 150 ms, then send `swww img`.
3. **Missing Tool Fallback**:
   - If `swww` executable not found: check for `hyprpaper` (`hyprctl hyprpaper ...`).
   - If no wallpaper daemon present: persist wallpaper path in `settings.json` under `desktop.wallpaper.path` and notify user via UI snackbar without crashing.

### 2.5 Multi-Monitor & Slideshow Mechanics
- Single Wallpaper mode: applies without `--outputs` (targets all displays).
- Per-Monitor mode: passes `--outputs <name>` per display tab.
- Slideshow: Managed via C++ `QTimer` reading `desktop.wallpaper.slideshow.intervalMinutes`, scanning selected directory, and picking random or sequential image paths.

---

## 3. Dynamic Colors & Material You Engine: matugen (Module 3)

### 3.1 Tool Capabilities & Version
- Installed binary: `/usr/bin/matugen` (version 4.2.0)

### 3.2 Critical Automation Finding: `--source-color-index 0`
**CRITICAL**: In matugen 4.x, running `matugen image <path>` without `--source-color-index` enters an interactive terminal prompt (`Select color using arrow keys...`) that hangs non-interactive GUI sub-processes indefinitely.
**Mandatory CLI Arguments:**
- From wallpaper: `matugen image <PATH> --dry-run -j hex -m <dark|light|smart> -t <SCHEME_TYPE> --source-color-index 0`
- From custom hex color: `matugen color hex <#HEX> --dry-run -j hex -m <dark|light|smart> -t <SCHEME_TYPE>`

### 3.3 Scheme Types Available
- `scheme-tonal-spot` (Default Material You)
- `scheme-content`
- `scheme-expressive`
- `scheme-fidelity`
- `scheme-fruit-salad`
- `scheme-monochrome`
- `scheme-neutral`
- `scheme-rainbow`
- `scheme-vibrant`

### 3.4 Output JSON Structure & Token Mapping
```json
{
  "colors": {
    "primary": { "dark": { "color": "#98ccf9" }, "light": { "color": "#2a638a" } },
    "on_primary": { "dark": { "color": "#003351" }, "light": { "color": "#ffffff" } },
    "primary_container": { "dark": { "color": "#0a4b70" }, "light": { "color": "#cae6ff" } },
    "on_primary_container": { "dark": { "color": "#cbe6ff" }, "light": { "color": "#001e30" } },
    "secondary": { "dark": { "color": "#b9c8da" }, "light": { "color": "#51606f" } },
    "tertiary": { "dark": { "color": "#d2bfe6" }, "light": { "color": "#67587a" } },
    "surface": { "dark": { "color": "#101417" }, "light": { "color": "#f8f9ff" } },
    "on_surface": { "dark": { "color": "#e1e2e8" }, "light": { "color": "#191c20" } },
    "surface_container": { "dark": { "color": "#1c2024" }, "light": { "color": "#eceef4" } },
    "surface_container_high": { "dark": { "color": "#272b2e" }, "light": { "color": "#e6e8ee" } },
    "surface_container_highest": { "dark": { "color": "#323539" }, "light": { "color": "#e0e3e8" } },
    "outline": { "dark": { "color": "#8c9198" }, "light": { "color": "#72787e" } },
    "outline_variant": { "dark": { "color": "#42474c" }, "light": { "color": "#c2c7ce" } }
  }
}
```

### 3.5 Integration Pipeline
1. `ColorPaletteModel` triggers `matugen` asynchronously in `QThread` / `QtConcurrent::run`.
2. Parses JSON tokens into `QVariantMap`.
3. Updates Quasar `Theme.qml` singleton properties live.
4. Generates `~/.config/quasar/colors.json` and updates `~/.cache/wal/colors.json` for external tools.
5. Sends IPC command to Hyprland to update `general:col.active_border` with primary accent.

---

## 4. Fontconfig & Typography Management (Module 4)

### 4.1 System Capabilities
- `libfontconfig.so.1` (version 2.18.3)
- Headers available: `/usr/include/fontconfig/fontconfig.h`
- CLI binary: `/usr/bin/fc-list`

### 4.2 Font Discovery Architecture
- **In-Process Discovery**: Use Qt6 `QFontDatabase::families()` combined with `QFontDatabase::isMonospace(family)` for instantaneous zero-spawn listing.
- **Categorization**:
  - Monospace (terminal, code editors): filter by `QFontDatabase::isMonospace(family)` or fontconfig `spacing=100/110`.
  - Proportional (UI, sans-serif, serif): general UI fonts (Inter, Roboto, Ubuntu, Cantarell, Noto Sans).

### 4.3 User Fontconfig File Generation (`~/.config/fontconfig/fonts.conf`)
Atomically written XML specification:
```xml
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
<fontconfig>
  <alias>
    <family>sans-serif</family>
    <prefer>
      <family>Inter</family>
      <family>Noto Sans</family>
    </prefer>
  </alias>
  <alias>
    <family>monospace</family>
    <prefer>
      <family>JetBrainsMono Nerd Font</family>
      <family>monospace</family>
    </prefer>
  </alias>
  <match target="font">
    <edit name="antialias" mode="assign">
      <bool>true</bool>
    </edit>
    <edit name="hinting" mode="assign">
      <bool>true</bool>
    </edit>
    <edit name="hintstyle" mode="assign">
      <const>hintslight</const>
    </edit>
    <edit name="rgba" mode="assign">
      <const>rgb</const>
    </edit>
    <edit name="lcdfilter" mode="assign">
      <const>lcddefault</const>
    </edit>
  </match>
</fontconfig>
```

---

## 5. XDG Icon & Cursor Themes Engine (Module 5)

### 5.1 XDG Theme Directory Search Hierarchy
1. `~/.icons/` (legacy user themes)
2. `~/.local/share/icons/` (modern user themes)
3. `/usr/local/share/icons/` (local system themes)
4. `/usr/share/icons/` (distro system themes)

### 5.2 Theme Type Distinction & `index.theme` Parsing
Each directory is scanned for `index.theme` (parsed via `QSettings` INI format):
- **Cursor Theme**: Directory contains a `cursors/` subdirectory (e.g. `Bibata-Modern-Classic`, `breeze_cursors`, `Adwaita`).
- **Icon Pack**: Directory contains icon resolution subdirectories (`scalable/`, `48x48/`, etc.) and `[Icon Theme]` section with `Directories=...`.

### 5.3 Live Application Protocol
1. **Hyprland Live Pointer**:
   ```bash
   hyprctl setcursor <THEME_NAME> <SIZE>
   ```
2. **Environment Export**:
   `XCURSOR_THEME`, `XCURSOR_SIZE`, `HYPRCURSOR_THEME`, `HYPRCURSOR_SIZE`.
3. **XDG Default Fallback (`~/.icons/default/index.theme`)**:
   ```ini
   [Icon Theme]
   Inherits=Bibata-Modern-Classic
   ```
4. **GTK 3/4 Settings (`~/.config/gtk-3.0/settings.ini` & `gtk-4.0`)**:
   ```ini
   [Settings]
   gtk-cursor-theme-name=Bibata-Modern-Classic
   gtk-cursor-theme-size=24
   gtk-icon-theme-name=Papirus-Dark
   ```

---

## 6. Shell Surface & Panel Layout Controls (Module 6)

### 6.1 Quickshell & Waybar Co-Existence
Quasar desktop uses Quickshell (`/usr/bin/quickshell`) with configuration located under `~/.config/quickshell/quasar/`. Waybar is also supported.

### 6.2 Settings Schema Attributes (`desktop.panel.*` & `desktop.notifications.*`)
- `desktop.panel.position`: `"top"` | `"bottom"`
- `desktop.panel.height`: integer (32 - 52 px)
- `desktop.panel.floating`: boolean (`true` = floating island, `false` = full-width docked)
- `desktop.panel.autoHide`: `"none"` | `"dodge"` | `"always"`
- `desktop.panel.modules`: array of enabled module identifiers (`["workspaces", "window-title", "media-player", "clock", "tray", "status"]`)
- `desktop.notifications.position`: `"topRight"` | `"topLeft"` | `"bottomRight"` | `"bottomLeft"`
- `desktop.notifications.timeoutMs`: integer (1000 - 15000 ms)

### 6.3 Live Hot-Reload Notification
When settings change, `SettingsStore` writes to `~/.config/quasar/settings.json` and emits D-Bus signal `org.quasar.Settings1.SettingChanged`. Quickshell watches the settings file and D-Bus signals for instantaneous UI repositioning without process restart.

---

## 7. Lock Screen Configuration: hyprlock (Module 7)

### 7.1 Configuration Specification (`~/.config/hypr/hyprlock.conf`)
Structure generated by `HyprlockConfigModel`:
```ini
# Generated by Quasar Control Center
general {
    disable_loading_bar = true
    hide_cursor = false
    grace = 0
}

background {
    monitor =
    path = /path/to/wallpaper.png
    blur_passes = 2
    blur_size = 8
    noise = 0.0117
    contrast = 0.8916
    brightness = 0.8172
    vibrancy = 0.1696
}

label {
    monitor =
    text = $TIME
    color = rgba(240, 240, 240, 0.95)
    font_size = 72
    font_family = Inter, Noto Sans
    position = 0, 100
    halign = center
    valign = center
}

label {
    monitor =
    text = cmd[update:5000] date +"%A, %d %B"
    color = rgba(200, 200, 200, 0.75)
    font_size = 16
    font_family = Inter, Noto Sans
    position = 0, 40
    halign = center
    valign = center
}

input-field {
    monitor =
    size = 280, 50
    outline_thickness = 2
    dots_size = 0.25
    dots_spacing = 0.25
    outer_color = rgba(124, 217, 162, 0.8)
    inner_color = rgba(25, 28, 32, 0.85)
    font_color = rgba(240, 240, 240, 0.95)
    fade_on_empty = false
    rounding = 14
    position = 0, -60
    halign = center
    valign = center
}
```

### 7.2 Idle Lock Integration (`~/.config/hypr/hypridle.conf`)
- Timeout value linked to `desktop.lockScreen.idleLockMinutes`.
- Generates `listener { timeout = <SECONDS>; on-timeout = loginctl lock-session; }`.

### 7.3 Live QML Preview Engine
`LockScreenPage.qml` embeds a simulated lock canvas rendering the active wallpaper, applied blur shader, real-time clock, date formatting, user avatar, and input pill in identical proportions to hyprlock.

---

## 8. Themes & Bundles Engine (Module 8 & Presets)

### 8.1 Unified Theme Package Specification
A Quasar Theme bundle (`.json`) encapsulates the full multi-dimensional visual state:
```json
{
  "id": "ember-glow",
  "name": "Ember Glow",
  "author": "Quasar",
  "version": 1,
  "wallpaper": "/usr/share/backgrounds/ember.png",
  "values": {
    "appearance.colorScheme": "dark",
    "appearance.accentSource": "custom",
    "appearance.accentColor": "#FF8A65",
    "appearance.cornerRadius": 16,
    "appearance.font.interface": "Inter",
    "appearance.font.monospace": "JetBrainsMono Nerd Font",
    "appearance.effects.blurEnabled": true,
    "appearance.effects.blurPasses": 4,
    "appearance.effects.blurSize": 10,
    "appearance.effects.shadows": true,
    "appearance.effects.shadowRange": 24,
    "windowManager.borderSize": 2,
    "windowManager.borderColorActive": "#FF8A65",
    "windowManager.borderColorInactive": "#3B2A26",
    "windowManager.gapsIn": 8,
    "windowManager.gapsOut": 16,
    "windowManager.animations.enabled": true
  }
}
```

### 8.2 Atomic Theme Transactions
- Applying a theme executes `SettingsController::beginTransaction()`, applies all keys simultaneously via `setMany()`, and commits.
- Generates a single Undo/Redo history step.
- Triggers all downstream backends (Hyprland IPC, swww, fontconfig, quickshell) in a single unified broadcast.

---

## 9. Security, Robustness & Hardening Matrix

### 9.1 Zero Shell Injection Mandate
1. **Rule**: **NEVER** use `system()`, `/bin/sh -c`, `sh -c`, or raw string interpolation for external process execution.
2. **Standard**: Always use `QProcess` with discrete argument vectors:
   ```cpp
   // CORRECT:
   QProcess process;
   process.start(QStringLiteral("swww"), {
       QStringLiteral("img"),
       imagePath,
       QStringLiteral("--outputs"),
       monitorName
   });

   // STRICTLY FORBIDDEN:
   // QProcess::startDetached("sh -c 'swww img " + imagePath + "'");
   ```

### 9.2 Argument & Path Sanitization
- **Hex Colors**: Validate using strict regex `^#[0-9a-fA-F]{6}$` before passing to CLI or config.
- **File Paths**: Use `QFileInfo::canonicalFilePath()`; reject paths with invalid characters, null bytes, or unreadable permissions.
- **Numeric Parameters**: Clamp to strict min/max ranges via `qBound()` before serialization.

### 9.3 Asynchronous Execution & UI Responsiveness
- **Rule**: Never call blocking `waitForFinished()` on the Qt GUI thread for external CLI commands (`matugen`, `fc-list`, `yay`, `swww`).
- **Implementation**: Execute via `QtConcurrent::run` or asynchronous `QProcess` signal connections (`&QProcess::finished`).

### 9.4 Graceful Degradation Matrix
| Dependency | Check Method | Behavior If Missing |
|---|---|---|
| `hyprctl` | `findExecutable` + `HYPRLAND_INSTANCE_SIGNATURE` | Disable live IPC; persist settings to JSON quietly |
| `swww` | `findExecutable("swww")` | Fallback to `hyprpaper` or record path in settings; notify user |
| `matugen` | `findExecutable("matugen")` | Fallback to built-in QColor luminance/palette algorithm |
| `hyprlock` | `findExecutable("hyprlock")` | Write config fragment; warn if user attempts test lock |
| `quickshell` | `findExecutable("quickshell")` | Write settings JSON; emit standard D-Bus notification |

---

## Conclusion & Architecture Sign-Off

The backend design completely bridges the gap between Quasar Control Center's Qt6/QML frontend and the underlying Linux/Hyprland desktop stack. Implementation can proceed with high confidence across all 8 modules.
