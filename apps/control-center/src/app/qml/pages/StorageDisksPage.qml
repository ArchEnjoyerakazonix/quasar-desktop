import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.Core
import Quasar.App

/*
 * StorageDisksPage.qml — диски и разделы.
 *
 * Всё, что здесь показано, спрошено у системы: lsblk отдаёт модель, серийный
 * номер, метки, файловые системы и занятое место, температура читается из
 * hwmon. Того, что узнать нельзя без прав администратора, здесь нет — раньше
 * на этом месте печаталось «Good (Healthy) • 38°C» для любого диска в любом
 * состоянии.
 *
 * Монтирование идёт через udisksctl: он спрашивает разрешение у polkit и не
 * требует ни root, ни записи в fstab. Создание, удаление и изменение размера
 * раздела отданы gnome-disks намеренно — они стоят данных, а не времени.
 */
PageScaffold {
    id: page

    Component.onCompleted: StorageModel.refreshDisks()

    Connections {
        target: StorageModel
        function onDiskActionFailed(message) {
            page.lastError = message
        }
    }

    property string lastError: ""

    // Отказ polkit и занятый раздел выглядят одинаково, если молчать.
    Rectangle {
        visible: page.lastError.length > 0
        Layout.fillWidth: true
        implicitHeight: errorText.implicitHeight + 24
        radius: Theme.radiusCard
        color: Qt.alpha(Theme.error, 0.16)

        RowLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 10

            Text {
                id: errorText
                Layout.fillWidth: true
                text: page.lastError
                wrapMode: Text.WordWrap
                color: Theme.onSurfaceColor
                font.pixelSize: Theme.fsCaption
            }

            GfButton {
                text: qsTr("Dismiss")
                onClicked: page.lastError = ""
            }
        }
    }

    SettingsGroup {
        title: qsTr("Drives and partitions")

        Repeater {
            model: StorageModel.diskList

            delegate: Rectangle {
                id: diskCard
                required property var modelData

                Layout.fillWidth: true
                implicitHeight: diskCol.implicitHeight + 28
                radius: Theme.radiusCard
                color: Theme.surfaceContainer

                ColumnLayout {
                    id: diskCol
                    anchors.fill: parent
                    anchors.margins: 14
                    spacing: 12

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12

                        GfIcon {
                            name: diskCard.modelData.removable ? "usb" : "hard-drive"
                            size: Theme.iconSize
                            color: Theme.primary
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                text: diskCard.modelData.modelName
                                color: Theme.onSurfaceColor
                                font.pixelSize: Theme.fsBody
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            Text {
                                // Только то, что известно: пустые поля не
                                // превращаются в пустые разделители.
                                text: {
                                    const bits = [diskCard.modelData.devPath,
                                                  diskCard.modelData.driveType,
                                                  diskCard.modelData.sizeStr]
                                    if (diskCard.modelData.bus.length > 0)
                                        bits.push(diskCard.modelData.bus)
                                    if (diskCard.modelData.tempStr.length > 0)
                                        bits.push(diskCard.modelData.tempStr)
                                    if (diskCard.modelData.serial.length > 0)
                                        bits.push(qsTr("S/N %1").arg(diskCard.modelData.serial))
                                    return bits.join("  •  ")
                                }
                                color: Theme.onSurfaceVariantColor
                                font.pixelSize: Theme.fsCaption
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }

                        GfButton {
                            text: qsTr("Partition…")
                            onClicked: StorageModel.openDiskUtility(diskCard.modelData.devPath)
                        }
                    }

                    Repeater {
                        model: diskCard.modelData.partitions

                        delegate: Rectangle {
                            id: partRow
                            required property var modelData

                            Layout.fillWidth: true
                            Layout.leftMargin: partRow.modelData.depth * 16
                            implicitHeight: partCol.implicitHeight + 20
                            radius: Theme.radiusCard
                            color: Theme.surfaceContainerHigh

                            ColumnLayout {
                                id: partCol
                                anchors.fill: parent
                                anchors.margins: 10
                                spacing: 6

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 10

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 1

                                        Text {
                                            text: partRow.modelData.label.length > 0
                                                  ? partRow.modelData.label + "  (" + partRow.modelData.partName + ")"
                                                  : partRow.modelData.partName
                                            color: Theme.onSurfaceColor
                                            font.pixelSize: Theme.fsCaption
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }

                                        Text {
                                            text: {
                                                const bits = [partRow.modelData.fstype,
                                                              partRow.modelData.sizeStr]
                                                if (partRow.modelData.isMounted)
                                                    bits.push(partRow.modelData.mountpoint)
                                                else
                                                    bits.push(qsTr("not mounted"))
                                                if (partRow.modelData.usedStr.length > 0)
                                                    bits.push(partRow.modelData.usedStr)
                                                return bits.join("  •  ")
                                            }
                                            color: Theme.onSurfaceVariantColor
                                            font.pixelSize: Theme.fsCaption
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }
                                    }

                                    GfButton {
                                        visible: partRow.modelData.isMounted
                                        text: qsTr("Open")
                                        onClicked: StorageModel.openPath(partRow.modelData.mountpoint)
                                    }

                                    GfButton {
                                        // Корень не размонтируешь, и предлагать
                                        // это значит обещать невозможное.
                                        visible: !partRow.modelData.isRoot
                                                 && partRow.modelData.mountable
                                        text: partRow.modelData.isMounted ? qsTr("Unmount") : qsTr("Mount")
                                        onClicked: partRow.modelData.isMounted
                                                   ? StorageModel.unmountPartition(partRow.modelData.devPath)
                                                   : StorageModel.mountPartition(partRow.modelData.devPath)
                                    }
                                }

                                // Полоса занятого места есть только там, где
                                // есть что мерить: у размонтированной файловой
                                // системы этого никто не считал.
                                Rectangle {
                                    visible: partRow.modelData.usedPercent >= 0
                                    Layout.fillWidth: true
                                    implicitHeight: 4
                                    radius: 2
                                    color: Qt.alpha(Theme.onSurfaceVariantColor, 0.25)

                                    Rectangle {
                                        width: parent.width * Math.min(1, partRow.modelData.usedPercent / 100)
                                        height: parent.height
                                        radius: parent.radius
                                        color: partRow.modelData.usedPercent > 90
                                               ? Theme.error : Theme.primary
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    SettingsGroup {
        title: qsTr("Beyond mounting")

        SettingRow {
            symbol: "shield-alert"
            interactive: false
            heading: qsTr("Creating, deleting and resizing happens in Disks")
            subtitle: qsTr("Those operations cost data, not time, and can only be tried on a real disk. A second implementation that has never been run end to end is more dangerous than none, so the button above opens GNOME Disks, which does this and asks before it acts.")
        }

        SettingRow {
            symbol: "info"
            interactive: false
            heading: qsTr("SMART health needs administrator rights")
            subtitle: qsTr("smartctl answers “Permission denied” without them, so health is not shown at all rather than shown as a guess. Temperature comes from the kernel's hwmon, which any user may read.")
        }
    }
}
