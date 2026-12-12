pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import "../../services"

/**
 * AppearancePage.qml — Material Design 3 Dynamic Theme & Matugen Configuration
 */
ScrollView {
    id: root

    contentWidth: availableWidth
    clip: true

    ColumnLayout {
        width: root.availableWidth
        spacing: 18

        // Header
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            Text {
                text: "Appearance & Theming"
                font.pixelSize: 18
                font.bold: true
                color: AppearanceService.colOnSurface
            }

            Text {
                text: "Configure Material Design 3 dynamic color palettes, dark mode, and accents."
                font.pixelSize: 12
                color: AppearanceService.colOnSurfaceVariant
            }
        }

        // Card 1: Mode Switcher (Dark / Light)
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: modeRow.implicitHeight + 24
            radius: 12
            color: AppearanceService.colSurfaceContainer
            border.color: AppearanceService.colOutlineVariant
            border.width: 1

            RowLayout {
                id: modeRow
                anchors.fill: parent
                anchors.margins: 14
                spacing: 12

                Text {
                    text: AppearanceService.isDark ? "🌙" : "☀️"
                    font.pixelSize: 22
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    Text {
                        text: "Color Mode"
                        font.pixelSize: 14
                        font.bold: true
                        color: AppearanceService.colOnSurface
                    }

                    Text {
                        text: AppearanceService.isDark ? "Dark Theme active" : "Light Theme active"
                        font.pixelSize: 11
                        color: AppearanceService.colOnSurfaceVariant
                    }
                }

                Rectangle {
                    Layout.preferredWidth: 100
                    Layout.preferredHeight: 32
                    radius: 16
                    color: AppearanceService.colPrimary

                    Text {
                        anchors.centerIn: parent
                        text: AppearanceService.isDark ? "Set Light" : "Set Dark"
                        font.pixelSize: 12
                        font.bold: true
                        color: AppearanceService.colOnPrimary
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            AppearanceService.setDarkMode(!AppearanceService.isDark);
                        }
                    }
                }
            }
        }

        // Card: Interface Language (English / Русский / 中文)
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: langCardCol.implicitHeight + 24
            radius: 12
            color: AppearanceService.colSurfaceContainer
            border.color: AppearanceService.colOutlineVariant
            border.width: 1

            ColumnLayout {
                id: langCardCol
                anchors.fill: parent
                anchors.margins: 14
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    Text {
                        text: "🌐"
                        font.pixelSize: 22
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        Text {
                            text: LocaleService.t("settings.language_title", "Interface Language")
                            font.pixelSize: 14
                            font.bold: true
                            color: AppearanceService.colOnSurface
                        }

                        Text {
                            text: LocaleService.t("settings.language_desc", "Select display language for Quasar desktop shell")
                            font.pixelSize: 11
                            color: AppearanceService.colOnSurfaceVariant
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Repeater {
                        model: LocaleService.supportedLanguages

                        delegate: Rectangle {
                            id: langBtn
                            required property var modelData

                            readonly property bool isSelected: LocaleService.currentLanguage === modelData.code

                            Layout.fillWidth: true
                            implicitHeight: 38
                            radius: 10
                            color: isSelected
                                ? AppearanceService.colPrimaryContainer
                                : (langMouseArea.containsMouse ? Qt.alpha(AppearanceService.colSurfaceContainerHigh, 0.9)
                                                               : AppearanceService.colSurfaceContainerHigh)
                            border.width: isSelected ? 2 : 1
                            border.color: isSelected ? AppearanceService.colPrimary : AppearanceService.colOutlineVariant

                            Behavior on color { ColorAnimation { duration: 140 } }

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: 8

                                Text {
                                    text: langBtn.modelData.icon
                                    font.pixelSize: 14
                                }

                                Text {
                                    text: langBtn.modelData.native
                                    font.pixelSize: 12
                                    font.bold: langBtn.isSelected
                                    color: langBtn.isSelected
                                        ? AppearanceService.colOnPrimaryContainer
                                        : AppearanceService.colOnSurface
                                }
                            }

                            MouseArea {
                                id: langMouseArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: LocaleService.setLanguage(langBtn.modelData.code)
                            }
                        }
                    }
                }
            }
        }

        // Card 1.5: Overview Style Switcher (3D Isometric Cube vs Flat 2D Grid)
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: overviewStyleLayout.implicitHeight + 24
            radius: 12
            color: AppearanceService.colSurfaceContainer
            border.color: AppearanceService.colOutlineVariant
            border.width: 1

            ColumnLayout {
                id: overviewStyleLayout
                anchors.fill: parent
                anchors.margins: 14
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Text {
                        text: "🪟"
                        font.pixelSize: 20
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        Text {
                            text: "Window Switcher Style (SUPER)"
                            font.pixelSize: 14
                            font.bold: true
                            color: AppearanceService.colOnSurface
                        }

                        Text {
                            text: "Choose between the 3D angled isometric cube and a Windows-style panel of window thumbnails."
                            font.pixelSize: 11
                            color: AppearanceService.colOnSurfaceVariant
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    // Option 1: 3D Isometric Cube
                    Rectangle {
                        id: isoOpt
                        readonly property bool selected: AppearanceService.overviewLayoutMode === "isometric"

                        Layout.fillWidth: true
                        implicitHeight: 40
                        radius: 8
                        color: selected ? AppearanceService.colPrimaryContainer : AppearanceService.colSurfaceContainerHigh
                        border.width: selected ? 2 : 1
                        border.color: selected ? AppearanceService.colPrimary : AppearanceService.colOutlineVariant

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 8

                            Text {
                                text: "⬡"
                                font.pixelSize: 16
                                color: isoOpt.selected ? AppearanceService.colOnPrimaryContainer : AppearanceService.colOnSurface
                            }

                            Text {
                                text: "3D Isometric Cube (Angled)"
                                font.pixelSize: 12
                                font.bold: isoOpt.selected
                                color: isoOpt.selected ? AppearanceService.colOnPrimaryContainer : AppearanceService.colOnSurface
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: AppearanceService.setOverviewLayoutMode("isometric")
                        }
                    }

                    // Option 2: Windows-style switcher
                    Rectangle {
                        id: windowsOpt
                        readonly property bool selected: AppearanceService.overviewLayoutMode === "windows"

                        Layout.fillWidth: true
                        implicitHeight: 40
                        radius: 8
                        color: windowsOpt.selected ? AppearanceService.colPrimaryContainer : AppearanceService.colSurfaceContainerHigh
                        border.width: windowsOpt.selected ? 2 : 1
                        border.color: windowsOpt.selected ? AppearanceService.colPrimary : AppearanceService.colOutlineVariant

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 8

                            Text {
                                text: "\u229E"
                                font.pixelSize: 16
                                color: windowsOpt.selected ? AppearanceService.colOnPrimaryContainer : AppearanceService.colOnSurface
                            }

                            Text {
                                text: "Windows Switcher (Panel)"
                                font.pixelSize: 12
                                font.bold: windowsOpt.selected
                                color: windowsOpt.selected ? AppearanceService.colOnPrimaryContainer : AppearanceService.colOnSurface
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: AppearanceService.setOverviewLayoutMode("windows")
                        }
                    }
                }
            }
        }

        // Card 1.5: Wallpaper QuickSwitcher Style (SUPER + W)
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: qsLayout.implicitHeight + 28
            radius: 12
            color: AppearanceService.colSurfaceContainer
            border.color: AppearanceService.colOutlineVariant
            border.width: 1

            ColumnLayout {
                id: qsLayout
                anchors.fill: parent
                anchors.margins: 14
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12

                    Text {
                        text: "🖼️"
                        font.pixelSize: 22
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2

                        Text {
                            text: "Wallpaper QuickSwitcher Style (SUPER + W)"
                            font.pixelSize: 14
                            font.bold: true
                            color: AppearanceService.colOnSurface
                        }

                        Text {
                            text: "Choose the visual concept and layout for the wallpaper switcher gallery."
                            font.pixelSize: 11
                            color: AppearanceService.colOnSurfaceVariant
                        }
                    }
                }

                GridLayout {
                    Layout.fillWidth: true
                    columns: 2
                    rowSpacing: 8
                    columnSpacing: 8

                    // 1. Floating Strip
                    Rectangle {
                        id: stripOpt
                        readonly property bool selected: AppearanceService.quickSwitcherStyle === "strip"
                        Layout.fillWidth: true
                        implicitHeight: 40
                        radius: 8
                        color: selected ? AppearanceService.colPrimaryContainer : AppearanceService.colSurfaceContainerHigh
                        border.width: selected ? 2 : 1
                        border.color: selected ? AppearanceService.colPrimary : AppearanceService.colOutlineVariant

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 8
                            Text { text: "🪟"; font.pixelSize: 15 }
                            Text {
                                text: "Floating Strip (Clean)"
                                font.pixelSize: 11
                                font.bold: stripOpt.selected
                                color: stripOpt.selected ? AppearanceService.colOnPrimaryContainer : AppearanceService.colOnSurface
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: AppearanceService.setQuickSwitcherStyle("strip")
                        }
                    }

                    // 2. macOS Island
                    Rectangle {
                        id: macosOpt
                        readonly property bool selected: AppearanceService.quickSwitcherStyle === "macos"
                        Layout.fillWidth: true
                        implicitHeight: 40
                        radius: 8
                        color: selected ? AppearanceService.colPrimaryContainer : AppearanceService.colSurfaceContainerHigh
                        border.width: selected ? 2 : 1
                        border.color: selected ? AppearanceService.colPrimary : AppearanceService.colOutlineVariant

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 8
                            Text { text: "🍏"; font.pixelSize: 15 }
                            Text {
                                text: "macOS Island (Frosted)"
                                font.pixelSize: 11
                                font.bold: macosOpt.selected
                                color: macosOpt.selected ? AppearanceService.colOnPrimaryContainer : AppearanceService.colOnSurface
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: AppearanceService.setQuickSwitcherStyle("macos")
                        }
                    }

                    // 3. 3D Cover Flow
                    Rectangle {
                        id: cfOpt
                        readonly property bool selected: AppearanceService.quickSwitcherStyle === "coverflow"
                        Layout.fillWidth: true
                        implicitHeight: 40
                        radius: 8
                        color: selected ? AppearanceService.colPrimaryContainer : AppearanceService.colSurfaceContainerHigh
                        border.width: selected ? 2 : 1
                        border.color: selected ? AppearanceService.colPrimary : AppearanceService.colOutlineVariant

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 8
                            Text { text: "💿"; font.pixelSize: 15 }
                            Text {
                                text: "3D Cover Flow (Apple TV)"
                                font.pixelSize: 11
                                font.bold: cfOpt.selected
                                color: cfOpt.selected ? AppearanceService.colOnPrimaryContainer : AppearanceService.colOnSurface
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: AppearanceService.setQuickSwitcherStyle("coverflow")
                        }
                    }

                    // 4. Bento Matrix
                    Rectangle {
                        id: bentoOpt
                        readonly property bool selected: AppearanceService.quickSwitcherStyle === "bento"
                        Layout.fillWidth: true
                        implicitHeight: 40
                        radius: 8
                        color: selected ? AppearanceService.colPrimaryContainer : AppearanceService.colSurfaceContainerHigh
                        border.width: selected ? 2 : 1
                        border.color: selected ? AppearanceService.colPrimary : AppearanceService.colOutlineVariant

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 8
                            Text { text: "🍱"; font.pixelSize: 15 }
                            Text {
                                text: "Bento Matrix (2 Rows)"
                                font.pixelSize: 11
                                font.bold: bentoOpt.selected
                                color: bentoOpt.selected ? AppearanceService.colOnPrimaryContainer : AppearanceService.colOnSurface
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: AppearanceService.setQuickSwitcherStyle("bento")
                        }
                    }
                }
            }
        }

        // Card 2: Preset Accent Color Chips
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: accentLayout.implicitHeight + 24
            radius: 12
            color: AppearanceService.colSurfaceContainer
            border.color: AppearanceService.colOutlineVariant
            border.width: 1

            ColumnLayout {
                id: accentLayout
                anchors.fill: parent
                anchors.margins: 14
                spacing: 12

                Text {
                    text: "Preset Accent Palettes (Matugen M3 Generator)"
                    font.pixelSize: 14
                    font.bold: true
                    color: AppearanceService.colOnSurface
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    Repeater {
                        model: [
                            { name: "Purple", hex: "#6750A4" },
                            { name: "Green", hex: "#2E7D32" },
                            { name: "Blue", hex: "#1565C0" },
                            { name: "Orange", hex: "#E65100" },
                            { name: "Red", hex: "#C62828" },
                            { name: "Cyan", hex: "#00838F" }
                        ]

                        delegate: Rectangle {
                            id: colorChip
                            required property var modelData

                            Layout.preferredWidth: 36
                            Layout.preferredHeight: 36
                            radius: 18
                            color: modelData.hex
                            border.color: AppearanceService.colOutline
                            border.width: chipMouseArea.containsMouse ? 2 : 1

                            MouseArea {
                                id: chipMouseArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    AppearanceService.generatePalette(colorChip.modelData.hex, AppearanceService.isDark ? "dark" : "light");
                                }
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        Layout.preferredWidth: 80
                        Layout.preferredHeight: 32
                        radius: 8
                        color: AppearanceService.colSurfaceContainerHighest

                        Text {
                            anchors.centerIn: parent
                            text: "Reset"
                            font.pixelSize: 12
                            color: AppearanceService.colOnSurface
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                AppearanceService.triggerFallback();
                            }
                        }
                    }
                }
            }
        }

        // Card 3: Active Material Design 3 Tokens Live Swatches
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: tokensLayout.implicitHeight + 24
            radius: 12
            color: AppearanceService.colSurfaceContainer
            border.color: AppearanceService.colOutlineVariant
            border.width: 1

            ColumnLayout {
                id: tokensLayout
                anchors.fill: parent
                anchors.margins: 14
                spacing: 12

                Text {
                    text: "Active Token Palette"
                    font.pixelSize: 14
                    font.bold: true
                    color: AppearanceService.colOnSurface
                }

                GridLayout {
                    Layout.fillWidth: true
                    columns: 3
                    rowSpacing: 8
                    columnSpacing: 8

                    Repeater {
                        model: [
                            { name: "Primary", col: AppearanceService.colPrimary, onCol: AppearanceService.colOnPrimary },
                            { name: "Primary Container", col: AppearanceService.colPrimaryContainer, onCol: AppearanceService.colOnPrimaryContainer },
                            { name: "Secondary", col: AppearanceService.colSecondary, onCol: AppearanceService.colOnSecondary },
                            { name: "Tertiary", col: AppearanceService.colTertiary, onCol: AppearanceService.colOnTertiary },
                            { name: "Surface", col: AppearanceService.colSurface, onCol: AppearanceService.colOnSurface },
                            { name: "Surface Container", col: AppearanceService.colSurfaceContainer, onCol: AppearanceService.colOnSurface }
                        ]

                        delegate: Rectangle {
                            id: swatchDelegate
                            required property var modelData

                            Layout.fillWidth: true
                            Layout.preferredHeight: 36
                            radius: 8
                            color: modelData.col

                            Text {
                                anchors.centerIn: parent
                                text: swatchDelegate.modelData.name
                                font.pixelSize: 11
                                font.bold: true
                                color: swatchDelegate.modelData.onCol
                            }
                        }
                    }
                }
            }
        }
    }
}
