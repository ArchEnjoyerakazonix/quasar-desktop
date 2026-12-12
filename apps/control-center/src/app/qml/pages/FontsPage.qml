import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.App
import Quasar.Core

PageScaffold {
    id: page

    // Typography Live Preview Box
    SettingsGroup {
        title: qsTr("Typography preview")

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 140
            radius: Theme.radiusCard
            color: Theme.surfaceContainer

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 18
                spacing: 8

                Text {
                    text: qsTr("The quick brown fox jumps over the lazy dog")
                    color: Theme.onSurfaceColor
                    font.family: FontConfig.currentInterfaceFont
                    font.pixelSize: Math.round(FontConfig.fontSize * 1.8)
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                Text {
                    text: qsTr("Grumpy wizards make toxic brew for the evil Queen and Jack. 1234567890 · $ € £ ¥")
                    color: Theme.onSurfaceVariantColor
                    font.family: FontConfig.currentInterfaceFont
                    font.pixelSize: FontConfig.fontSize + 3
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 32
                    radius: 6
                    color: Theme.surfaceContainerHighest

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        anchors.right: parent.right
                        anchors.rightMargin: 10
                        text: "const render = (tree) => Hyprland.dispatch('exec', tree);"
                        color: Theme.primary
                        font.family: FontConfig.currentMonospaceFont + ", monospace"
                        font.pixelSize: FontConfig.fontSize + 2
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }

    // Font Families
    SettingsGroup {
        title: qsTr("Font families")

        ComboBoxRow {
            id: uiFontCombo
            symbol: "code"
            heading: qsTr("Interface font")
            subtitle: qsTr("Default font for shell, menus and control center")
            model: FontConfig.interfaceFonts
            currentIndex: {
                let idx = FontConfig.interfaceFonts.indexOf(FontConfig.currentInterfaceFont);
                return idx >= 0 ? idx : 0;
            }
            onActivated: index => {
                if (index >= 0 && index < FontConfig.interfaceFonts.length) {
                    FontConfig.setInterfaceFont(FontConfig.interfaceFonts[index]);
                }
            }
        }

        ComboBoxRow {
            id: monoFontCombo
            symbol: "code"
            heading: qsTr("Monospace font")
            subtitle: qsTr("Fixed-width font for terminals, code and editors")
            model: FontConfig.monospaceFonts
            currentIndex: {
                let idx = FontConfig.monospaceFonts.indexOf(FontConfig.currentMonospaceFont);
                return idx >= 0 ? idx : 0;
            }
            onActivated: index => {
                if (index >= 0 && index < FontConfig.monospaceFonts.length) {
                    FontConfig.setMonospaceFont(FontConfig.monospaceFonts[index]);
                }
            }
        }
    }

    // Size & Rendering
    SettingsGroup {
        title: qsTr("Size & rendering")

        SliderRow {
            id: fontSizeSlider
            symbol: "sliders"
            heading: qsTr("Base font size")
            subtitle: qsTr("Base point size for UI text")
            from: 8
            to: 24
            stepSize: 1
            value: FontConfig.fontSize
            suffix: " pt"
            onMoved: FontConfig.setFontSize(Math.round(value))
        }

        ComboBoxRow {
            id: hintingCombo
            symbol: "sparkles"
            heading: qsTr("Font hinting & antialiasing")
            subtitle: qsTr("Subpixel smoothing quality for crisp text rendering")
            model: [
                qsTr("Subpixel RGB (Slight hinting - Recommended)"),
                qsTr("Grayscale (Medium hinting)"),
                qsTr("Full hinting"),
                qsTr("None")
            ]
            currentIndex: {
                if (FontConfig.hinting === "slight") return 0;
                if (FontConfig.hinting === "medium") return 1;
                if (FontConfig.hinting === "full") return 2;
                if (FontConfig.hinting === "none") return 3;
                return 0;
            }
            onActivated: index => {
                if (index === 0) {
                    FontConfig.setHinting("slight");
                    FontConfig.setAntialiasing(true);
                    FontConfig.setSubpixel("rgb");
                } else if (index === 1) {
                    FontConfig.setHinting("medium");
                    FontConfig.setAntialiasing(true);
                    FontConfig.setSubpixel("none");
                } else if (index === 2) {
                    FontConfig.setHinting("full");
                    FontConfig.setAntialiasing(true);
                    FontConfig.setSubpixel("rgb");
                } else if (index === 3) {
                    FontConfig.setHinting("none");
                    FontConfig.setAntialiasing(false);
                    FontConfig.setSubpixel("none");
                }
            }
        }

        SwitchRow {
            symbol: "sparkles"
            heading: qsTr("Antialiasing")
            subtitle: qsTr("Smooth font outlines and curve rasterization")
            checked: FontConfig.antialiasing
            onToggled: FontConfig.setAntialiasing(checked)
        }
    }
}
