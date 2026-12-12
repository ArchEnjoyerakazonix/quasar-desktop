# Teamwork Project Prompt — Draft

> Status: Ready for launch — awaiting user approval.
> Goal: Craft prompt → get user approval → delegate to teamwork_preview
> Requested team: Small focused team

This is a single self-contained refactoring task; keep it small and focused.
Refactor the Quasar Status Bar into a "capsule-based" island design using the existing `quasar/widgets/` library and `AppearanceService` tokens.

Working directory: `/home/example/.config/quickshell/quasar/`
Integrity mode: development

## Requirements

### R1. Create `BarCapsule.qml`
In `widgets/BarCapsule.qml`, create a reusable container:
- `radius: AppearanceService.rounding.full`
- `color: AppearanceService.colSurfaceContainer`
- `border.width: 1`, `border.color: AppearanceService.colOutlineVariant`
- Include `StyledShadow` (blur 0.3, opacity 0.25, vertical offset 2).
- Contains a `Row` with `AppearanceService.spacing.normal` for children.
- **CRITICAL**: Identify and fix the root cause of the "top glowing line" artifact that currently plagues `StyledShadow` usage (is it the `border.color` blending, or the shadow configuration?). Apply this fix so capsules have a pure shadow, without any light bleeding/glowing on the top edge.

### R2. Refactor `StatusBar.qml`
Change the main bar surface to `color: "transparent"`. Replace the existing layout with a `RowLayout` containing three `BarCapsule` items separated by `Item { Layout.fillWidth: true }`:
1. Left Capsule: `WorkspacesWidget`
2. Center Capsule: `ClockWidget`
3. Right Capsule: `RowLayout` with `SystemTrayWidget` and `QuickSettingsToggle`

### R3. Refactor Child Widgets
- **`SystemTrayWidget.qml`**: Wrap each tray icon in a `RippleButton` (`implicitWidth/Height: 24`, transparent background, `colBackgroundHover: AppearanceService.colSurfaceContainerHigh`, small radius).
- **`QuickSettingsToggle.qml`**: Remove any custom `Rectangle` background/radius, as it now lives inside the right `BarCapsule`.
- **`ClockWidget.qml`**: Use `AppearanceService.fontSize.normal` for the time and `AppearanceService.fontSize.small` (with `colOnSurfaceVariant` color) for the date to establish typographic hierarchy.

## Acceptance Criteria

### Compilation & Integration
- [ ] Running `qs -c quasar` (or syntax checking) throws zero QML errors or warnings.
- [ ] No hardcoded numbers for radius, spacing, or font sizes remain in the refactored files.

### Visual Architecture & Artifacts
- [ ] **MANDATORY**: You MUST take a real screenshot of the newly refactored Status Bar running live on the screen and include it in your final report.
- [ ] **NO GLOW**: Verify visually (via the screenshot) that there is absolutely no light/glow artifact along the top edge of any capsule.
- [ ] The Status Bar surface itself is completely transparent.
- [ ] The elements are grouped into exactly three distinct visual capsules (Left, Center, Right) with drop shadows.
- [ ] Multi-monitor support: The `Variants { model: Quickshell.screens }` setup scales gracefully on different monitor widths (using `Layout.fillWidth: true` between capsules) without overflowing or collapsing.
- [ ] System Tray icons have interactive ripple button wrappers.
- [ ] Clock widget displays clear typographic hierarchy between time and date.
