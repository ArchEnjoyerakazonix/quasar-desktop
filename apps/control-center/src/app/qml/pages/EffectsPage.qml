import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.App
import Quasar.Core

PageScaffold {
    id: page

    // Live Desktop Preview reflecting corner radius and blur
    DesktopPreviewCard {
        cornerRadius: HyprlandEffectsModel.cornerRadius
    }

    Connections {
        target: HyprlandEffectsModel
        function onAnimationTested() {
            testAnimBox.scale = 0.8
            bounceAnim.restart()
        }
    }

    // Geometry & Rounding
    SettingsGroup {
        title: qsTr("Window geometry")

        SliderRow {
            id: cornerRadiusSlider
            symbol: "sparkles"
            heading: qsTr("Corner rounding radius")
            subtitle: qsTr("Curvature radius for all application windows")
            from: 0
            to: 24
            stepSize: 2
            value: HyprlandEffectsModel.cornerRadius
            suffix: " px"
            onMoved: {
                HyprlandEffectsModel.setCornerRadius(value)
            }
        }

        NavRow {
            symbol: "layout"
            heading: qsTr("Window gaps")
            subtitle: qsTr("Inner and outer spacing live with the tiling layout")
            target: "desktop/tiling"
        }
    }

    // Blur & Opacity
    SettingsGroup {
        title: qsTr("Glassmorphism & blur")

        SwitchRow {
            symbol: "sparkles"
            heading: qsTr("Hardware Kawase blur")
            subtitle: qsTr("GPU dual-filtering background blur on translucent windows")
            checked: HyprlandEffectsModel.blurEnabled
            onToggled: (checked) => {
                HyprlandEffectsModel.setBlurEnabled(checked)
            }
        }

        SliderRow {
            symbol: "sliders"
            heading: qsTr("Blur intensity (Passes)")
            subtitle: qsTr("Number of blur iterations")
            from: 1
            to: 5
            stepSize: 1
            value: HyprlandEffectsModel.blurPasses
            suffix: " passes"
            onMoved: {
                HyprlandEffectsModel.setBlurPasses(value)
            }
        }

        SliderRow {
            symbol: "sliders"
            heading: qsTr("Active window opacity")
            subtitle: qsTr("Transparency level for focused window")
            from: 70
            to: 100
            stepSize: 2
            value: HyprlandEffectsModel.activeOpacity
            suffix: "%"
            onMoved: {
                HyprlandEffectsModel.setActiveOpacity(value)
            }
        }

        SliderRow {
            symbol: "sliders"
            heading: qsTr("Inactive window opacity")
            subtitle: qsTr("Transparency level for background windows")
            from: 60
            to: 100
            stepSize: 2
            value: HyprlandEffectsModel.inactiveOpacity
            suffix: "%"
            onMoved: {
                HyprlandEffectsModel.setInactiveOpacity(value)
            }
        }
    }

    // Animation & Motion Playground
    SettingsGroup {
        title: qsTr("Animation & motion physics")

        ComboBoxRow {
            symbol: "motion"
            heading: qsTr("Window & workspace animation mode")
            subtitle: {
                switch (HyprlandEffectsModel.animationPreset) {
                    case "snappy": return qsTr("Fast popin 90%, instant window move, rapid slide")
                    case "spring": return qsTr("Dynamic popin 50% with elastic bounce and spring overshoot")
                    case "minimal": return qsTr("Pure fade transitions, zero movement or geometric scaling")
                    default: return qsTr("Smooth Apple-style popin 65%, natural inertia, slidefade workspaces")
                }
            }
            model: HyprlandEffectsModel.animationPresets
            currentIndex: {
                switch (HyprlandEffectsModel.animationPreset) {
                    case "snappy": return 0
                    case "smooth": return 1
                    case "spring": return 2
                    case "minimal": return 3
                    default: return 1
                }
            }
            onActivated: (index) => {
                const modes = ["snappy", "smooth", "spring", "minimal"]
                HyprlandEffectsModel.setAnimationPreset(modes[index] || "smooth")
            }
        }

        SliderRow {
            symbol: "sliders"
            heading: qsTr("Animation speed multiplier")
            subtitle: qsTr("Global transition speed scaling")
            from: 0.1
            to: 3.0
            stepSize: 0.1
            value: HyprlandEffectsModel.animationSpeed
            suffix: "x"
            onMoved: {
                HyprlandEffectsModel.setAnimationSpeed(value)
            }
        }

    }
}
