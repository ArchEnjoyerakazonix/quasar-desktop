// qml/components/ComboBoxRow.qml
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.App

SettingRow {
    id: r
    property alias model: combo.model
    property alias currentIndex: combo.currentIndex
    property alias currentText: combo.currentText
    property alias currentValue: combo.currentValue
    property int comboWidth: 220
    property bool searchable: true
    signal activated(int index)

    function getItemText(idx) {
        if (!combo.model || idx < 0 || idx >= (combo.model.length ?? combo.model.count ?? 0)) return "";
        let item = combo.model[idx];
        if (typeof item === "string") return item;
        if (typeof item === "object" && item !== null) {
            return item.name || item.text || item.title || item.code || "";
        }
        return String(item);
    }

    property var filteredIndices: {
        let list = [];
        let len = combo.model ? (combo.model.length ?? combo.model.count ?? 0) : 0;
        for (let i = 0; i < len; i++) list.push(i);
        return list;
    }

    function updateFilter() {
        let q = searchInput.text.trim().toLowerCase();
        let len = combo.model ? (combo.model.length ?? combo.model.count ?? 0) : 0;
        let res = [];
        for (let i = 0; i < len; i++) {
            let txt = getItemText(i).toLowerCase();
            if (q.length === 0 || txt.indexOf(q) !== -1) {
                res.push(i);
            }
        }
        r.filteredIndices = res;
    }

    ComboBox {
        id: combo
        Layout.preferredWidth: r.comboWidth
        Layout.rightMargin: 12

        onActivated: index => r.activated(index)

        background: Rectangle {
            implicitHeight: 32
            radius: Theme.radiusCard
            color: combo.pressed ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh
            border.width: 1
            border.color: combo.activeFocus ? Theme.primary : Theme.outlineVariant
        }

        contentItem: Text {
            leftPadding: 10
            rightPadding: combo.indicator.width + 10
            text: r.getItemText(combo.currentIndex) || combo.displayText
            font.pixelSize: Theme.fsBody
            color: Theme.onSurfaceColor
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }

        indicator: GfIcon {
            x: combo.width - width - 8
            y: combo.topPadding + (combo.availableHeight - height) / 2
            name: "chevron-right"
            size: 14
            color: Theme.onSurfaceVariantColor
            rotation: combo.popup.visible ? 90 : 0
            Behavior on rotation { NumberAnimation { duration: Theme.durShort } }
        }

        popup: Popup {
            id: comboPopup
            y: combo.height + 4
            width: Math.max(combo.width, 260)
            implicitHeight: Math.min(320, popupLayout.implicitHeight + 12)
            padding: 6

            onOpened: {
                searchInput.text = "";
                r.updateFilter();
                if (r.searchable && (combo.model?.length ?? 0) > 4) {
                    searchInput.forceActiveFocus();
                }
            }

            background: Rectangle {
                radius: Theme.radiusCard
                color: Theme.surfaceContainerHigh
                border.width: 1
                border.color: Theme.outlineVariant
            }

            contentItem: ColumnLayout {
                id: popupLayout
                spacing: 6

                // Search Bar with Magnifying Glass
                Rectangle {
                    visible: r.searchable && (combo.model ? (combo.model.length ?? combo.model.count ?? 0) > 4 : false)
                    Layout.fillWidth: true
                    implicitHeight: 32
                    radius: Theme.radiusCard - 2
                    color: Theme.surfaceContainerHighest
                    border.width: 1
                    border.color: searchInput.activeFocus ? Theme.primary : Theme.outlineVariant

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        spacing: 6

                        GfIcon {
                            name: "search"
                            size: 14
                            color: searchInput.activeFocus ? Theme.primary : Theme.onSurfaceVariantColor
                        }

                        TextInput {
                            id: searchInput
                            Layout.fillWidth: true
                            color: Theme.onSurfaceColor
                            font.pixelSize: Theme.fsBody
                            verticalAlignment: Text.AlignVCenter
                            clip: true

                            Text {
                                text: qsTr("Search...")
                                color: Theme.onSurfaceVariantColor
                                font.pixelSize: Theme.fsBody
                                visible: !searchInput.text && !searchInput.inputMethodComposing
                                verticalAlignment: Text.AlignVCenter
                            }

                            onTextChanged: r.updateFilter()

                            Keys.onReturnPressed: {
                                if (r.filteredIndices.length > 0) {
                                    r.activated(r.filteredIndices[0]);
                                    comboPopup.close();
                                }
                            }
                        }

                        // Clear Button (✕)
                        Text {
                            visible: searchInput.text.length > 0
                            text: "✕"
                            font.pixelSize: 11
                            color: Theme.onSurfaceVariantColor
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    searchInput.text = "";
                                    r.updateFilter();
                                }
                            }
                        }
                    }
                }

                // Results List
                ListView {
                    id: listView
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    implicitHeight: Math.min(220, count * 32)
                    clip: true
                    model: r.filteredIndices

                    ScrollIndicator.vertical: ScrollIndicator { }

                    delegate: ItemDelegate {
                        required property int modelData
                        required property int index

                        width: listView.width
                        height: 32

                        readonly property bool isCurrent: modelData === combo.currentIndex

                        background: Rectangle {
                            radius: Theme.radiusCard - 2
                            color: isCurrent ? Theme.primaryContainer : (hovered ? Theme.hoverLayer : "transparent")
                        }

                        contentItem: Text {
                            text: r.getItemText(modelData)
                            color: isCurrent ? Theme.onPrimaryColor : Theme.onSurfaceColor
                            font.pixelSize: Theme.fsBody
                            verticalAlignment: Text.AlignVCenter
                            leftPadding: 8
                            elide: Text.ElideRight
                        }

                        // Присваивать combo.currentIndex здесь нельзя: присваивание
                        // рвёт привязку, которую страница задала к своей модели, и
                        // поле навсегда застывает на том, куда нажали, — даже если
                        // настройка не применилась. Так и было: в поле стояло
                        // "Spring", а подпись под ним описывала Fluid, потому что
                        // подпись привязку сохранила, а поле нет.
                        //
                        // Теперь сообщаем о выборе и ждём, что скажет модель. Все
                        // 66 списков приложения привязывают currentIndex, так что
                        // показывать станет нечего только тогда, когда настройка
                        // и правда не применилась — а это и надо видеть.
                        onClicked: {
                            r.activated(modelData);
                            comboPopup.close();
                        }
                    }
                }

                // Empty State
                Text {
                    visible: r.filteredIndices.length === 0
                    Layout.fillWidth: true
                    Layout.topMargin: 12
                    Layout.bottomMargin: 12
                    text: qsTr("No matching options")
                    color: Theme.onSurfaceVariantColor
                    font.pixelSize: Theme.fsCaption
                    horizontalAlignment: Text.AlignHCenter
                }
            }
        }
    }
}
