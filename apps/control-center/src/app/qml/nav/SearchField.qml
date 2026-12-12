import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.App
import Quasar.Core

FocusScope {
    id: root

    signal picked()
    implicitHeight: 32

    PageFilterModel {
        id: pageResults
        sourceModel: Pages.model
        query: field.text
    }

    // Individual settings, not just pages: the schema carries a title and
    // keywords for every key, and pages.json says which page owns it.
    SettingsSearchModel {
        id: settingResults
        query: field.text
        limit: 6
    }

    function goToPage(pageId) {
        field.text = ""
        field.focus = false
        Nav.navigate(pageId)
        root.picked()
    }

    function goToSetting(pageId, key) {
        field.text = ""
        field.focus = false
        // The row carrying this key flashes once the page is up.
        Nav.navigate(pageId, key)
        root.picked()
    }

    GfTextField {
        id: field
        anchors.fill: parent
        focus: true
        symbol: "search"
        placeholderText: qsTr("Find a setting")

        Keys.onEscapePressed: { field.text = ""; field.focus = false }
        Keys.onReturnPressed: {
            if (settingResults.count > 0)
                root.goToSetting(settingResults.pageIdAt(0), settingResults.keyAt(0))
            else if (pageResults.count > 0)
                root.goToPage(pageResults.idAt(0))
        }
    }

    Popup {
        id: popup
        y: field.height + 4
        width: field.width
        padding: 4
        visible: field.activeFocus && field.text.length > 0
                 && (pageResults.count > 0 || settingResults.count > 0)
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutsideParent

        background: Rectangle {
            color: Theme.surfaceContainerHigh
            radius: Theme.radiusCard
            border.color: Theme.outlineVariant
            border.width: 1
        }

        contentItem: ColumnLayout {
            spacing: 2

            Text {
                visible: settingResults.count > 0
                text: qsTr("Settings")
                color: Theme.onSurfaceVariantColor
                font.pixelSize: Theme.fsSmall
                font.weight: Font.DemiBold
                Layout.leftMargin: 10
                Layout.topMargin: 4
            }

            Repeater {
                model: settingResults

                delegate: ItemDelegate {
                    id: settingItem
                    required property int index
                    required property string key
                    required property string title
                    required property string pagePath
                    required property string pageId
                    required property string symbol

                    Layout.fillWidth: true
                    height: 42
                    onClicked: root.goToSetting(pageId, key)

                    background: Rectangle {
                        radius: 6
                        color: settingItem.hovered ? Theme.hoverLayer : "transparent"
                    }

                    contentItem: RowLayout {
                        spacing: 10

                        GfIcon {
                            name: symbol
                            size: 16
                            color: Theme.primary
                            Layout.leftMargin: 6
                        }

                        ColumnLayout {
                            spacing: 0
                            Layout.fillWidth: true
                            Text {
                                text: title
                                color: Theme.onSurfaceColor
                                font.pixelSize: Theme.fsBody
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                            Text {
                                text: pagePath
                                color: Theme.onSurfaceVariantColor
                                font.pixelSize: Theme.fsSmall
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }
                    }
                }
            }

            Rectangle {
                visible: settingResults.count > 0 && pageResults.count > 0
                Layout.fillWidth: true
                Layout.leftMargin: 8
                Layout.rightMargin: 8
                implicitHeight: 1
                color: Theme.outlineVariant
            }

            Text {
                visible: pageResults.count > 0
                text: qsTr("Pages")
                color: Theme.onSurfaceVariantColor
                font.pixelSize: Theme.fsSmall
                font.weight: Font.DemiBold
                Layout.leftMargin: 10
            }

            Repeater {
                model: pageResults

                delegate: ItemDelegate {
                    id: pageItem
                    required property string id
                    required property string title
                    required property string subtitle
                    required property string symbol

                    Layout.fillWidth: true
                    height: 42
                    onClicked: root.goToPage(id)

                    background: Rectangle {
                        radius: 6
                        color: pageItem.hovered ? Theme.hoverLayer : "transparent"
                    }

                    contentItem: RowLayout {
                        spacing: 10

                        GfIcon {
                            name: symbol
                            size: 16
                            color: Theme.onSurfaceVariantColor
                            Layout.leftMargin: 6
                        }

                        ColumnLayout {
                            spacing: 0
                            Layout.fillWidth: true
                            Text {
                                text: title
                                color: Theme.onSurfaceColor
                                font.pixelSize: Theme.fsBody
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                            Text {
                                text: subtitle
                                color: Theme.onSurfaceVariantColor
                                font.pixelSize: Theme.fsSmall
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }
                    }
                }
            }
        }
    }
}
