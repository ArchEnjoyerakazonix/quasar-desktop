# Orchestration Master Plan

## Project Overview
Quasar Control Center: Personalization Engine
Implement production-grade C++20 / Qt6 backends, models, configuration persistence, IPC bindings, automated test suite, and QML integration for all 8 Personalization pages:
1. R1: Themes & Bundles Engine (ThemesPage.qml + ThemeManager)
2. R2: Wallpaper Management & Live Gallery (WallpaperPage.qml + WallpaperModel)
3. R3: Dynamic Colors & Accent Engine (ColorsPage.qml + ColorPaletteModel)
4. R4: Fonts & Typography Management (FontsPage.qml + FontConfigModel)
5. R5: Icons & Cursors Engine (CursorsPage.qml + IconThemeModel)
6. R6: Shell Surfaces & Layout Controls (ShellSurfacesPage.qml + ShellConfigModel)
7. R7: Effects, Blur & Window Animations (EffectsPage.qml + HyprlandEffectsModel)
8. R8: Lock Screen Configuration (LockScreenPage.qml + HyprlockConfigModel)

## Execution Phases

### Phase 0: Survey & Discovery
- Dispatch 3 parallel exploratory agents:
  - `explorer_codebase`: Existing QML pages, current mock models, C++ architecture, quasar_core, CMake build setup.
  - `explorer_backends`: System backend capabilities, Hyprland IPC socket, swww CLI, matugen CLI, fontconfig APIs / CLI, XDG icons/cursors specs, hyprlock config parser/writer, process execution security.
  - `spec_miner`: Comprehensive requirement mining across all 8 modules (R1-R8), exact properties, signals, slots, QML bindings, settings schema, test requirements.
- Merge reports into `PROJECT.md` (Architecture, Feature Inventory, Milestones M1-M8, Interface Contracts, Code Layout).

### Phase 1: Dual Track Dispatch
- **Track 1: E2E Testing Orchestrator**
  - Opaque-box test infrastructure and comprehensive test suite (Tiers 1-4).
  - Generates `TEST_INFRA.md` and signals completion via `TEST_READY.md`.
- **Track 2: Implementation Track**
  - Milestone Sub-Orchestrators (M1 through M8) decomposing each module into Explorer -> Worker -> Reviewer -> Challenger -> Auditor iteration loops.

### Phase 2: Final Milestone & Adversarial Hardening
- **Phase 2A (E2E Test Pass)**: Run 100% of the E2E test suite (Tiers 1-4) against the live implementation, fixing any discrepancies.
- **Phase 2B (Adversarial Coverage Hardening)**: White-box testing, fuzzing/boundary tests, shell-injection resistance, stress testing under missing tool environments.

### Phase 3: Verification & Final Reporting
- Clean build verification with zero warnings.
- Passing test suite report.
- Completion report delivered to parent.
