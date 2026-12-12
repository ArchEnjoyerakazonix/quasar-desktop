## 2026-09-02T15:53:57Z

You are Worker 2 (Fonts, Icons & Cursors Specialist) for Quasar Control Center.
Your working directory is: /home/example/quasar-control-center/.agents/worker_group2
The project workspace is: /home/example/quasar-control-center
You MUST read /home/example/quasar-control-center/ORIGINAL_REQUEST.md and /home/example/quasar-control-center/PROJECT.md before starting work.
Also inspect /home/example/quasar-control-center/.agents/survey_spec_miner/survey_spec_report.md and /home/example/quasar-control-center/.agents/survey_backends/survey_backends_report.md.

MANDATORY INTEGRITY WARNING:
DO NOT CHEAT. All implementations must be genuine. DO NOT hardcode test results, create dummy/facade implementations, or circumvent the intended task. A teamwork_preview_auditor will independently verify your work. Integrity violations WILL be detected and your work WILL be rejected.

Scope & File Ownership:
- `src/core/FontConfigModel.h` and `src/core/FontConfigModel.cpp` (NEW)
- `src/core/IconThemeModel.h` and `src/core/IconThemeModel.cpp` (NEW)
- `src/app/qml/pages/FontsPage.qml` (Refactor: replace mock arrays with live FontConfigModel bindings)
- `src/app/qml/pages/CursorsPage.qml` (Refactor: replace mock arrays with live IconThemeModel bindings)
- Register `FontConfigModel` and `IconThemeModel` in `src/core/CMakeLists.txt`

Implementation Details:
1. `FontConfigModel`:
   - Discover interface and monospace fonts via `QFontDatabase` and `fontconfig`.
   - Properties: `interfaceFonts` (`QStringList`), `monospaceFonts` (`QStringList`), `currentInterfaceFont`, `currentMonospaceFont`, `fontSize` (int, default 10, range 8-24), `hinting` (QString: "none", "slight", "medium", "full"), `antialiasing` (bool), `subpixel` (QString: "rgb", "bgr", "none").
   - Slots / methods: `setInterfaceFont(QString)`, `setMonospaceFont(QString)`, `setFontSize(int)`, `setHinting(QString)`, `setAntialiasing(bool)`, `setSubpixel(QString)`.
   - Persist settings to `SettingsStore` (`appearance.fontFamily`, `appearance.monospaceFont`, `appearance.fontSize`, `appearance.fontHinting`, `appearance.fontAntialiasing`, `appearance.fontSubpixel`), and write atomic XML to `~/.config/fontconfig/fonts.conf` or invoke `gsettings set org.gnome.desktop.interface font-name ...` without shell injection.
2. `IconThemeModel`:
   - Scan `/usr/share/icons`, `~/.local/share/icons`, `~/.icons`. Parse `index.theme` for Name, Comment, Inherits, and identify icon themes vs cursor themes (has `cursors/` dir).
   - Properties: `iconThemes` (`QVariantList` of {id, name, comment, isCurrent}), `cursorThemes` (`QVariantList` of {id, name, comment, isCurrent}), `currentIconTheme`, `currentCursorTheme`, `cursorSize` (int), `availableCursorSizes` (`QList<int>`: 16, 24, 32, 48).
   - Slots / methods: `setIconTheme(QString)`, `setCursorTheme(QString)`, `setCursorSize(int)`.
   - Live compositor update: invoke `hyprctl setcursor <theme> <size>` via parameterized QProcess; update `~/.icons/default/index.theme` and GTK `settings.ini`.
3. In `FontsPage.qml`:
   - Bind font ComboBoxes to `FontConfig.interfaceFonts` and `FontConfig.monospaceFonts`.
   - Bind font size slider, hinting ComboBox, antialiasing switch.
   - Update live sample card text with current font family and size.
4. In `CursorsPage.qml`:
   - Bind icon ComboBox to `IconThemes.iconThemes`.
   - Bind cursor ComboBox to `IconThemes.cursorThemes`.
   - Bind cursor size slider/combobox to `IconThemes.cursorSize`.
   - Ensure pointer hover target responds to cursor changes.
5. Verify compilation with `cmake --build /home/example/quasar-control-center/build -j$(nproc)`.

Output:
Write `changes.md` and `handoff.md` in your working directory.
Use send_message to notify parent when done.
