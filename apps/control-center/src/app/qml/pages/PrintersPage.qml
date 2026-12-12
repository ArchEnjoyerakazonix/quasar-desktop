import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.App
import Quasar.Core

PageScaffold {
    id: page

    SettingsGroup {
        title: qsTr("Printing service (CUPS)")

        SettingRow {
            symbol: "printer"
            heading: PrintersModel.cupsRunning ? qsTr("CUPS print daemon is active") : qsTr("CUPS print daemon is stopped")
            subtitle: PrintersModel.defaultPrinter.length > 0 ? (qsTr("Default: ") + PrintersModel.defaultPrinter) : qsTr("No default printer set")

            trailing: GfButton {
                          variant: "filled"
                text: qsTr("Refresh")
                icon.name: "refresh-cw"
                onClicked: PrintersModel.refresh()
            }
        }
    }

    SettingsGroup {
        title: qsTr("Installed printers & scanners")

        Repeater {
            model: PrintersModel.printers

            delegate: ExpanderRow {
                symbol: "printer"
                heading: modelData.name
                subtitle: modelData.status

                primary: StatusPill {
                    visible: modelData.isDefault
                    text: qsTr("Default")
                    tone: "accent"
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    GfButton {
                        text: qsTr("Print test page")
                        onClicked: PrintersModel.printTestPage(modelData.name)
                    }

                    GfButton {
                        visible: !modelData.isDefault
                        variant: "filled"
                        text: qsTr("Set as default")
                        onClicked: PrintersModel.setDefaultPrinter(modelData.name)
                    }

                    GfButton {
                        variant: "danger"
                        text: qsTr("Cancel queued jobs")
                        onClicked: PrintersModel.cancelJobs(modelData.name)
                    }

                    Item { Layout.fillWidth: true }
                }
            }
        }

        EmptyState {
            visible: PrintersModel.printers.length === 0
            symbol: "printer"
            heading: qsTr("No printers configured")
            message: qsTr("Add a printer in CUPS and it will show up here.")
        }
    }
}
