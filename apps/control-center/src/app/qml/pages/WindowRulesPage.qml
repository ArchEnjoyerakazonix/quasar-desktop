import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.App
import Quasar.Core

PageScaffold {
    id: page

    property var inspectedWindow: null
    property string selectedAction: "float"
    property string targetCriteria: ""
    property string actionValue: ""

    SettingsGroup {
        title: qsTr("Window inspector & picker")

        SettingRow {
            symbol: "crosshair"
            heading: qsTr("Inspect active window")
            subtitle: page.inspectedWindow ? (page.inspectedWindow.class + " — " + page.inspectedWindow.title) : qsTr("Click to read the currently focused application's metadata")

            trailing: GfButton {
                text: qsTr("Pick active window")
                icon.name: "crosshair"
                onClicked: {
                    const win = HyprlandDesktopModel.inspectActiveWindow()
                    if (win && win.class) {
                        page.inspectedWindow = win
                        targetInput.text = "class:^(" + win.class + ")$"
                    }
                }
            }
        }

        // Display details when inspected
        Rectangle {
            visible: page.inspectedWindow !== null
            Layout.fillWidth: true
            implicitHeight: inspectCol.implicitHeight + 20
            radius: Theme.radiusCard
            color: Theme.surfaceContainerLow
            border.width: 1
            border.color: Theme.outlineVariant

            ColumnLayout {
                id: inspectCol
                anchors.fill: parent
                anchors.margins: 12
                spacing: 6

                Text {
                    text: qsTr("Detected window metadata:")
                    color: Theme.primary
                    font.pixelSize: Theme.fsSmall
                    font.weight: Font.DemiBold
                }
                Text {
                    text: page.inspectedWindow ? ("Class: " + page.inspectedWindow.class) : ""
                    color: Theme.onSurfaceColor
                    font.pixelSize: Theme.fsSmall
                }
                Text {
                    text: page.inspectedWindow ? ("Initial Class: " + page.inspectedWindow.initialClass) : ""
                    color: Theme.onSurfaceVariantColor
                    font.pixelSize: Theme.fsSmall
                }
                Text {
                    text: page.inspectedWindow ? ("Title: " + page.inspectedWindow.title) : ""
                    color: Theme.onSurfaceVariantColor
                    font.pixelSize: Theme.fsSmall
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }
        }
    }

    SettingsGroup {
        title: qsTr("Add new window rule")

        SettingRow {
            symbol: "plus-circle"
            heading: qsTr("Rule specification")
            subtitle: qsTr("Choose the action and application selector criteria")

            trailing: RowLayout {
                spacing: 8

                GfComboBox {
                    id: actionCombo
                    model: [
                        { text: qsTr("Float"), value: "float" },
                        { text: qsTr("Center"), value: "center" },
                        { text: qsTr("Pin"), value: "pin" },
                        { text: qsTr("Tile"), value: "tile" },
                        { text: qsTr("No Blur"), value: "noblur" },
                        { text: qsTr("Opacity 0.9"), value: "opacity", param: "0.9 0.9" }
                    ]
                    textRole: "text"
                    valueRole: "value"
                    currentIndex: 0
                    onActivated: page.selectedAction = currentValue
                }

                GfTextField {
                    id: targetInput
                    placeholderText: qsTr("class:^([A-Za-z0-9_]+)$")
                    implicitWidth: 200
                }

                GfButton {
                    variant: "filled"
                    text: qsTr("Add rule")
                    enabled: targetInput.text.trim().length > 0
                    onClicked: {
                        const item = actionCombo.model[actionCombo.currentIndex]
                        const param = item.param || ""
                        HyprlandDesktopModel.addRule(actionCombo.currentValue, targetInput.text.trim(), param)
                        targetInput.text = ""
                        page.inspectedWindow = null
                    }
                }
            }
        }
    }

    SettingsGroup {
        title: qsTr("Active window rules")

        Repeater {
            model: HyprlandDesktopModel.rules

            delegate: SettingRow {
                symbol: "split"
                heading: modelData.action + (modelData.value ? (" (" + modelData.value + ")") : "")
                subtitle: modelData.criteria

                trailing: IconButton {
                    symbol: "trash-2"
                    tooltip: qsTr("Remove rule")
                    onClicked: HyprlandDesktopModel.removeRule(index)
                }
            }
        }

        Item {
            visible: HyprlandDesktopModel.rules.length === 0
            Layout.fillWidth: true
            implicitHeight: 60

            Text {
                anchors.centerIn: parent
                text: qsTr("No custom window rules defined yet.")
                color: Theme.onSurfaceVariantColor
                font.pixelSize: Theme.fsBody
            }
        }
    }
}
