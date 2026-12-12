import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import QtQuick.Dialogs
import Quasar.App
import Quasar.Core

TaskbarPageBase {
    id: page

    // =========================================================================
    // Group 2: Color, Transparency & Glassmorphism
    // =========================================================================
    // =========================================================================
    // Group 1: Shape — how the bar sits on the screen
    // =========================================================================
    SettingsValue { id: barShapeVal; path: "appearance.sidebar.shape" }
    SettingsValue { id: barIslandGapVal; path: "appearance.sidebar.islandGap" }
    SettingsValue { id: barIslandRadiusVal; path: "appearance.sidebar.islandRadius" }

    /// Читаем через SettingsValue, а не вызовом: вызов — не свойство, и
    /// список с ползунками не шли бы следом за настройкой. Это ровно та
    /// ловушка, о которой предупреждает комментарий на HomePage.
    readonly property string currentShape: barShapeVal.value || "edge"

    SettingsGroup {
        title: qsTr("Shape")

        ComboBoxRow {
            highlightKey: "appearance.sidebar.shape"
            symbol: "layout"
            heading: qsTr("How the bar sits on screen")
            subtitle: qsTr("Against the edge, as one floating island, or as separate plates under each group")
            model: [
                qsTr("Edge (flush, square corners, full width)"),
                qsTr("Island (detached from every edge, rounded, stops short of the sides)"),
                qsTr("Groups (a rounded plate under each group, wallpaper showing between)")
            ]
            currentIndex: {
                if (page.currentShape === "island") return 1
                if (page.currentShape === "groups") return 2
                return 0
            }
            onActivated: (index) => {
                const shapes = ["edge", "island", "groups"]
                Settings.setValue("appearance.sidebar.shape", shapes[index] || "edge")
            }
        }

        SliderRow {
            // Зазор есть только у оторванных форм: у прижатой к краю ему
            // нечего задавать, и показывать его там значит врать.
            visible: page.currentShape !== "edge"
            highlightKey: "appearance.sidebar.islandGap"
            symbol: "spacing"
            heading: qsTr("Gap")
            subtitle: qsTr("Distance from the screen edges, and between the group plates")
            from: 0
            to: 40
            stepSize: 1
            value: (barIslandGapVal.value !== undefined
                    && barIslandGapVal.value !== null) ? barIslandGapVal.value : 8
            onMoved: Settings.setValue("appearance.sidebar.islandGap", Math.round(value))
        }

        SliderRow {
            visible: page.currentShape !== "edge"
            highlightKey: "appearance.sidebar.islandRadius"
            symbol: "rounded_corner"
            heading: qsTr("Corner radius")
            subtitle: qsTr("Zero rounds the ends fully, so the bar reads as a pill rather than a plate")
            from: 0
            to: 40
            stepSize: 1
            value: (barIslandRadiusVal.value !== undefined
                    && barIslandRadiusVal.value !== null) ? barIslandRadiusVal.value : 0
            onMoved: Settings.setValue("appearance.sidebar.islandRadius", Math.round(value))
        }
    }

    SettingsGroup {
        title: qsTr("Color, transparency & glassmorphism")

        ComboBoxRow {
            highlightKey: "appearance.sidebar.backgroundMode"
            symbol: "layout"
            heading: qsTr("Bar background style mode")
            subtitle: qsTr("Choose between translucent glassmorphism, 100% solid fill, or transparent")
            model: [
                "Glassmorphism (Translucent glass with blur)",
                "Solid Fill (100% opaque solid background color)",
                "Transparent (No background fill, only floating widgets)"
            ]
            currentIndex: {
                if (currentBackgroundMode === "solid") return 1
                if (currentBackgroundMode === "transparent") return 2
                return 0
            }
            onActivated: (index) => {
                const modes = ["glass", "solid", "transparent"]
                Settings.setValue("appearance.sidebar.backgroundMode", modes[index] || "glass")
            }
        }

        // Info Banner for Transparent Mode
        Rectangle {
            visible: currentBackgroundMode === "transparent"
            Layout.fillWidth: true
            implicitHeight: 46
            radius: Theme.radiusCard
            color: Qt.alpha(Theme.primary, 0.08)
            border.width: 1
            border.color: Qt.alpha(Theme.primary, 0.28)

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                spacing: 10

                GfIcon {
                    name: "info"
                    size: 16
                    color: Theme.primary
                }

                Text {
                    text: qsTr("Transparent mode active: bar background hull and outline are hidden. Floating widgets are displayed directly on the desktop.")
                    color: Theme.onSurfaceColor
                    font.pixelSize: 11
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }
            }
        }

        ComboBoxRow {
            visible: currentBackgroundMode !== "transparent"
            symbol: "palette"
            heading: qsTr("Bar background colour")
            subtitle: qsTr("Following the wallpaper re-derives the bar every time the background changes; the other two hold still. Overridden while \u201cColorize shell panels and dock\u201d is on.")
            model: [
                qsTr("Follow the wallpaper"),
                qsTr("Accent tint"),
                qsTr("Custom colour")
            ]
            currentIndex: {
                if (currentColorMode === "accent") return 1
                if (currentColorMode === "custom") return 2
                return 0
            }
            onActivated: (index) => {
                if (index === 0) {
                    // The colour is derived, so the stored custom one is left
                    // alone: switching back to "Custom" should return the
                    // colour the user picked, not a constant from a dead theme.
                    Settings.setValue("appearance.sidebar.colorMode", "default")
                } else if (index === 1) {
                    Settings.setValue("appearance.sidebar.colorMode", "accent")
                } else if (index === 2) {
                    Settings.setValue("appearance.sidebar.colorMode", "custom")
                }
            }
        }

        // Interactive Custom RGB / HEX Color Row (Background)
        SettingRow {
            visible: currentBackgroundMode !== "transparent" && currentColorMode === "custom"
            symbol: "sparkles"
            heading: qsTr("Interactive background RGB")
            subtitle: qsTr("Selected color: %1 — Click swatch or badge to open color dialog").arg(String(currentCustomColor).toUpperCase())

            RowLayout {
                spacing: 10
                Layout.rightMargin: 12

                // Clickable Color Swatch Preview
                Rectangle {
                    width: 34
                    height: 34
                    radius: 17
                    color: currentCustomColor
                    border.width: 2
                    border.color: Theme.outline
                    scale: swatchArea.containsMouse ? 1.12 : 1.0
                    Behavior on scale { NumberAnimation { duration: 120 } }

                    MouseArea {
                        id: swatchArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: barColorDialog.open()
                    }
                }

                // HEX Badge / Button
                Rectangle {
                    implicitWidth: hexLabel.implicitWidth + 20
                    implicitHeight: 32
                    radius: 6
                    color: hexBtnArea.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh
                    border.width: 1
                    border.color: hexBtnArea.containsMouse ? Theme.primary : Theme.outlineVariant

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 6

                        GfIcon {
                            name: "edit"
                            size: 14
                            color: Theme.primary
                        }

                        Text {
                            id: hexLabel
                            text: String(currentCustomColor).toUpperCase()
                            font.family: "monospace"
                            font.pixelSize: 12
                            font.bold: true
                            color: Theme.onSurfaceColor
                        }
                    }

                    MouseArea {
                        id: hexBtnArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: barColorDialog.open()
                    }
                }
            }
        }

        // Quick Preset Swatches Bar (Background)
        Rectangle {
            visible: currentBackgroundMode !== "transparent" && currentColorMode === "custom"
            Layout.fillWidth: true
            implicitHeight: 52
            radius: Theme.radiusCard
            color: Theme.surfaceContainer
            border.width: 1
            border.color: Theme.outlineVariant

            RowLayout {
                anchors.centerIn: parent
                spacing: 10

                Repeater {
                    model: [
                        { name: "Jet Black", color: "#000000" },
                        { name: "Retro Olive", color: "#0a130c" },
                        { name: "Sage Forest", color: "#17231a" },
                        { name: "Deep Moss", color: "#1b281e" },
                        { name: "Catppuccin Mocha", color: "#1e1e2e" },
                        { name: "Tokyo Night", color: "#1a1b26" },
                        { name: "Gruvbox Dark", color: "#282828" },
                        { name: "Nord Slate", color: "#2e3440" },
                        { name: "Cyberpunk Navy", color: "#0b1021" },
                        { name: "Dracula", color: "#282a36" }
                    ]

                    delegate: AbstractButton {
                        id: preBtn
                        implicitWidth: 32
                        implicitHeight: 32
                        hoverEnabled: true

                        readonly property bool isSelected: currentColorMode === "custom" && String(currentCustomColor).toUpperCase() === String(modelData.color).toUpperCase()

                        background: Rectangle {
                            radius: 16
                            color: modelData.color
                            border.width: isSelected ? 3 : (preBtn.hovered ? 2 : 1)
                            border.color: isSelected ? Theme.primary : (preBtn.hovered ? Theme.onSurfaceColor : Theme.outlineVariant)
                            scale: preBtn.pressed ? 0.92 : (preBtn.hovered ? 1.15 : 1.0)
                            Behavior on scale { NumberAnimation { duration: 120 } }
                        }

                        onClicked: {
                            Settings.setMany({
                                "appearance.sidebar.colorMode": "custom",
                                "appearance.sidebar.customColor": modelData.color
                            })
                        }
                    }
                }
            }
        }

        // ---------------------------------------------------------------------
        // Widget & Capsule Color Controls
        // ---------------------------------------------------------------------
        ComboBoxRow {
            symbol: "palette"
            heading: qsTr("Widgets & capsules color mode")
            subtitle: qsTr("Select color theme for buttons, workspaces, badges and telemetry capsules")
            // The bar draws its islands as one material, so a hue per widget has
            // nothing to apply to. What is left are the choices that still reach
            // the shell.
            model: [
                qsTr("Match the bar (recommended)"),
                qsTr("System accent"),
                qsTr("Custom colour")
            ]
            currentIndex: {
                if (currentWidgetColorMode === "accent") return 1
                if (currentWidgetColorMode === "custom") return 2
                return 0
            }
            onActivated: (index) => {
                const modes = ["default", "accent", "custom"]
                Settings.setValue("appearance.sidebar.widgetColorMode", modes[index])
            }
        }





        // Interactive Custom RGB / HEX Color Row (Widgets)
        SettingRow {
            visible: currentWidgetColorMode === "custom"
            symbol: "sparkles"
            heading: qsTr("Interactive widget RGB color")
            subtitle: qsTr("Selected color: %1 — Click swatch or badge to open color dialog").arg(String(currentWidgetColor).toUpperCase())

            RowLayout {
                spacing: 10
                Layout.rightMargin: 12

                // Clickable Color Swatch Preview
                Rectangle {
                    width: 34
                    height: 34
                    radius: 17
                    color: currentWidgetColor
                    border.width: 2
                    border.color: Theme.outline
                    scale: wSwatchArea.containsMouse ? 1.12 : 1.0
                    Behavior on scale { NumberAnimation { duration: 120 } }

                    MouseArea {
                        id: wSwatchArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: widgetColorDialog.open()
                    }
                }

                // HEX Badge / Button
                Rectangle {
                    implicitWidth: wHexLabel.implicitWidth + 20
                    implicitHeight: 32
                    radius: 6
                    color: wHexBtnArea.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh
                    border.width: 1
                    border.color: wHexBtnArea.containsMouse ? Theme.primary : Theme.outlineVariant

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 6

                        GfIcon {
                            name: "edit"
                            size: 14
                            color: Theme.primary
                        }

                        Text {
                            id: wHexLabel
                            text: String(currentWidgetColor).toUpperCase()
                            font.family: "monospace"
                            font.pixelSize: 12
                            font.bold: true
                            color: Theme.onSurfaceColor
                        }
                    }

                    MouseArea {
                        id: wHexBtnArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: widgetColorDialog.open()
                    }
                }
            }
        }

        // Quick Preset Swatches Bar (Widgets)
        Rectangle {
            visible: currentWidgetColorMode === "custom"
            Layout.fillWidth: true
            implicitHeight: 52
            radius: Theme.radiusCard
            color: Theme.surfaceContainer
            border.width: 1
            border.color: Theme.outlineVariant

            RowLayout {
                anchors.centerIn: parent
                spacing: 10

                Repeater {
                    model: [
                        { name: "Sage Olive", color: "#8da877" },
                        { name: "Emerald Green", color: "#4ade80" },
                        { name: "Mint Fresh", color: "#2dd4bf" },
                        { name: "Sky Cyan", color: "#38bdf8" },
                        { name: "Lavender Purple", color: "#c084fc" },
                        { name: "Rose Coral", color: "#fb7185" },
                        { name: "Sunset Orange", color: "#fb923c" },
                        { name: "Warm Amber", color: "#f59e0b" },
                        { name: "Electric Lime", color: "#a3e635" },
                        { name: "Pure White", color: "#ffffff" }
                    ]

                    delegate: AbstractButton {
                        id: wPreBtn
                        implicitWidth: 32
                        implicitHeight: 32
                        hoverEnabled: true

                        readonly property bool isSelected: currentWidgetColorMode === "custom" && String(currentWidgetColor).toUpperCase() === String(modelData.color).toUpperCase()

                        background: Rectangle {
                            radius: 16
                            color: modelData.color
                            border.width: isSelected ? 3 : (wPreBtn.hovered ? 2 : 1)
                            border.color: isSelected ? Theme.primary : (wPreBtn.hovered ? Theme.onSurfaceColor : Theme.outlineVariant)
                            scale: wPreBtn.pressed ? 0.92 : (wPreBtn.hovered ? 1.15 : 1.0)
                            Behavior on scale { NumberAnimation { duration: 120 } }
                        }

                        onClicked: {
                            Settings.setMany({
                                "appearance.sidebar.widgetColorMode": "custom",
                                "appearance.sidebar.widgetColor": modelData.color
                            })
                        }
                    }
                }
            }
        }

        // Option to toggle colored capsule frames on/off
        SwitchRow {
            highlightKey: "appearance.sidebar.widgetFrames"
            id: swWidgetFrames
            symbol: "layout"
            heading: qsTr("Widget capsule frames")
            // Капсула рисуется под группой, а не под каждым виджетом: ряд из
            // одиннадцати пилюль читается как забор, и числа внутри перестают
            // быть строкой. Групп три — рабочие столы с меню, значки
            // приложений, показания.
            subtitle: qsTr("A rounded plate under each group on the bar: workspaces and menus, app icons, readouts")
            checked: currentWidgetFrames
            onToggled: Settings.setValue("appearance.sidebar.widgetFrames", swWidgetFrames.checked)
        }

        // Option to customize widget corner radius / rounded frames
        SliderRow {
            highlightKey: "appearance.sidebar.widgetRadius"
            heading: qsTr("Widget corner radius")
            subtitle: qsTr("Roundness of all widget frames (%1 px) — 0: sharp, 4: classic, 8: rounded, 12+: pill capsule").arg(currentWidgetRadius)
            value: currentWidgetRadius
            from: 0
            to: 14
            stepSize: 1
            onMoved: Settings.setValue("appearance.sidebar.widgetRadius", value)
        }

        // Option for circular app dock icons
        SwitchRow {
            highlightKey: "appearance.sidebar.dockRoundIcons"
            id: swDockRoundIcons
            symbol: "circle"
            heading: qsTr("Circular dock app icons")
            subtitle: qsTr("Render taskbar/dock application buttons as smooth circles instead of rounded rectangles")
            checked: currentDockRoundIcons
            onToggled: Settings.setValue("appearance.sidebar.dockRoundIcons", swDockRoundIcons.checked)
        }

        // Text & Inscription Color Mode ComboBox
        ComboBoxRow {
            highlightKey: "appearance.sidebar.textColorMode"
            heading: qsTr("Sidebar text & icon color mode")
            subtitle: qsTr("Color palette for all labels, inscriptions, and icons on the bar")
            model: [
                qsTr("Smart Adaptive Contrast (Dark on light capsules, crisp on dark bar)"),
                qsTr("Uniform Custom Color (RGB / HEX)"),
                qsTr("System Accent Match"),
                qsTr("Classic Contrast")
            ]
            currentIndex: {
                if (currentTextColorMode === "custom") return 1
                if (currentTextColorMode === "accent") return 2
                if (currentTextColorMode === "default") return 3
                return 0 // "auto"
            }
            onActivated: index => {
                if (index === 0) {
                    Settings.setValue("appearance.sidebar.textColorMode", "auto")
                } else if (index === 1) {
                    Settings.setValue("appearance.sidebar.textColorMode", "custom")
                } else if (index === 2) {
                    Settings.setValue("appearance.sidebar.textColorMode", "accent")
                } else if (index === 3) {
                    Settings.setValue("appearance.sidebar.textColorMode", "default")
                }
            }
        }

        // Interactive Custom RGB / HEX Color Row (Text)
        SettingRow {
            visible: currentTextColorMode === "custom"
            symbol: "palette"
            heading: qsTr("Interactive text RGB color")
            subtitle: qsTr("Selected color: %1 — Click swatch or badge to open color dialog").arg(String(currentTextColor).toUpperCase())

            RowLayout {
                spacing: 10
                Layout.rightMargin: 12

                // Clickable Color Swatch Preview
                Rectangle {
                    width: 34
                    height: 34
                    radius: 17
                    color: currentTextColor
                    border.width: 2
                    border.color: Theme.outline
                    scale: tSwatchArea.containsMouse ? 1.12 : 1.0
                    Behavior on scale { NumberAnimation { duration: 120 } }

                    MouseArea {
                        id: tSwatchArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: textColorDialog.open()
                    }
                }

                // HEX Badge / Button
                Rectangle {
                    implicitWidth: tHexLabel.implicitWidth + 20
                    implicitHeight: 32
                    radius: 6
                    color: tHexBtnArea.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh
                    border.width: 1
                    border.color: tHexBtnArea.containsMouse ? Theme.primary : Theme.outlineVariant

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 6

                        GfIcon {
                            name: "edit"
                            size: 14
                            color: Theme.primary
                        }

                        Text {
                            id: tHexLabel
                            text: String(currentTextColor).toUpperCase()
                            font.family: "monospace"
                            font.pixelSize: 12
                            font.bold: true
                            color: Theme.onSurfaceColor
                        }
                    }

                    MouseArea {
                        id: tHexBtnArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: textColorDialog.open()
                    }
                }
            }
        }

        // Quick Preset Swatches Bar (Text)
        Rectangle {
            visible: currentTextColorMode === "custom"
            Layout.fillWidth: true
            implicitHeight: 52
            radius: Theme.radiusCard
            color: Theme.surfaceContainer
            border.width: 1
            border.color: Theme.outlineVariant

            RowLayout {
                anchors.centerIn: parent
                spacing: 10

                Repeater {
                    model: [
                        { name: "Pure White", color: "#ffffff" },
                        { name: "Pure Black", color: "#000000" },
                        { name: "Sage Olive", color: "#8da877" },
                        { name: "Emerald Green", color: "#4ade80" },
                        { name: "Mint Fresh", color: "#2dd4bf" },
                        { name: "Sky Cyan", color: "#38bdf8" },
                        { name: "Lavender Purple", color: "#c084fc" },
                        { name: "Rose Coral", color: "#fb7185" },
                        { name: "Sunset Orange", color: "#fb923c" },
                        { name: "Warm Amber", color: "#f59e0b" },
                        { name: "Electric Lime", color: "#a3e635" }
                    ]

                    delegate: AbstractButton {
                        id: tPreBtn
                        implicitWidth: 32
                        implicitHeight: 32
                        hoverEnabled: true

                        readonly property bool isSelected: currentTextColorMode === "custom" && String(currentTextColor).toUpperCase() === String(modelData.color).toUpperCase()

                        background: Rectangle {
                            radius: 16
                            color: modelData.color
                            border.width: isSelected ? 3 : (tPreBtn.hovered ? 2 : 1)
                            border.color: isSelected ? Theme.primary : (tPreBtn.hovered ? Theme.onSurfaceColor : Theme.outlineVariant)
                            scale: tPreBtn.pressed ? 0.92 : (tPreBtn.hovered ? 1.15 : 1.0)
                            Behavior on scale { NumberAnimation { duration: 120 } }
                        }

                        onClicked: {
                            Settings.setMany({
                                "appearance.sidebar.textColorMode": "custom",
                                "appearance.sidebar.textColor": modelData.color
                            })
                        }
                    }
                }
            }
        }

        SliderRow {
            highlightKey: "appearance.sidebar.opacity"
            // У прозрачного бара фона нет, но меню и шторки, выросшие из
            // него, берут прозрачность отсюда же (BarSurface в оболочке).
            // Ползунок прятался в этом режиме, и в настройках застревало
            // старое значение, которое нечем было подвинуть.
            visible: currentBackgroundMode === "glass" || currentBackgroundMode === "transparent"
            symbol: "contrast"
            heading: currentBackgroundMode === "transparent"
                     ? qsTr("Menu and panel opacity")
                     : qsTr("Bar background opacity")
            subtitle: currentBackgroundMode === "transparent"
                      ? qsTr("The bar itself stays clear; menus and panels opened from it use this")
                      : qsTr("Glassmorphism transparency and desktop blur level")
            from: 20
            to: 100
            stepSize: 5
            suffix: "%"
            value: currentOpacity
            onMoved: {
                Settings.setValue("appearance.sidebar.opacity", Math.round(value))
            }
        }

        SwitchRow {
            highlightKey: "appearance.sidebar.border"
            id: swBorder
            visible: currentBackgroundMode !== "transparent"
            symbol: "square"
            heading: qsTr("Crisp perimeter border")
            subtitle: qsTr("Draw high-contrast vintage olive outline around the bar")
            checked: currentBorder
            onToggled: Settings.setValue("appearance.sidebar.border", swBorder.checked)
        }

        SwitchRow {
            highlightKey: "appearance.sidebar.showDividers"
            id: swDividers
            symbol: "layout"
            heading: qsTr("Module vertical dividers")
            subtitle: qsTr("Thin vertical separator lines between bar sections (workspaces, menus, title)")
            checked: currentShowDividers
            onToggled: Settings.setValue("appearance.sidebar.showDividers", swDividers.checked)
        }

        SwitchRow {
            highlightKey: "appearance.sidebar.showWindowContent"
            id: swWindowContent
            symbol: "subtitles"
            heading: qsTr("Window title content")
            subtitle: qsTr("Show window content details in brackets after app name, e.g. kitty[~]")
            checked: currentShowWindowContent
            onToggled: Settings.setValue("appearance.sidebar.showWindowContent", swWindowContent.checked)
        }

        SliderRow {
            highlightKey: "appearance.sidebar.windowTitleWidth"
            visible: currentShowWindowContent || page.isModuleActive("windowTitle")
            symbol: "ruler"
            heading: qsTr("Window title maximum width")
            subtitle: qsTr("Allowed space for window title before truncating: %1 px").arg(Math.round(value))
            from: 80
            to: 1200
            stepSize: 20
            value: page.currentWindowTitleWidth
            onMoved: Settings.setValue("appearance.sidebar.windowTitleWidth", Math.round(value))
        }
    }

    ColorDialog {
        id: widgetColorDialog
        title: qsTr("Choose Widgets & Capsules Color (RGB / HEX)")
        selectedColor: currentWidgetColor
        onAccepted: {
            Settings.setMany({
                "appearance.sidebar.widgetColorMode": "custom",
                "appearance.sidebar.widgetColor": selectedColor.toString()
            })
        }
    }


    ColorDialog {
        id: textColorDialog
        title: qsTr("Choose Sidebar Text Color (RGB / HEX)")
        selectedColor: currentTextColor
        onAccepted: {
            Settings.setMany({
                "appearance.sidebar.textColorMode": "custom",
                "appearance.sidebar.textColor": selectedColor.toString()
            })
        }
    }
}
