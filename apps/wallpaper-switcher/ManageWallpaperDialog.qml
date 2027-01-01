import QtQuick
import QtQuick.Controls

Item {
    id: dialog
    anchors.fill: parent
    visible: false
    z: 500

    property var targetItem: null
    property bool confirmDelete: false
    property bool isLiquidGlass: false
    property bool isDarkScheme: true

    signal renameRequested(var item, string newName)
    signal deleteRequested(var item)
    signal closeRequested()

    function getBaseName(item) {
        if (!item) return "";
        const filename = item.filename || "";
        const ext = item.ext || "";
        if (ext && filename.toLowerCase().endsWith(ext.toLowerCase())) {
            return filename.substring(0, filename.length - ext.length);
        }
        const dot = filename.lastIndexOf(".");
        return dot > 0 ? filename.substring(0, dot) : filename;
    }

    function openFor(item) {
        if (!item) return;
        targetItem = item;
        confirmDelete = false;
        nameInput.text = getBaseName(item);
        visible = true;
        nameInput.forceActiveFocus();
        nameInput.selectAll();
    }

    function close() {
        visible = false;
        confirmDelete = false;
        targetItem = null;
        dialog.closeRequested();
    }

    function confirmRename() {
        if (!targetItem) return;
        const newName = nameInput.text.trim();
        if (newName.length === 0) return;
        dialog.renameRequested(targetItem, newName);
        dialog.close();
    }

    Timer {
        id: deleteTimer
        interval: 4000
        repeat: false
        onTriggered: {
            dialog.confirmDelete = false;
        }
    }

    // Modal Dimmed Backdrop
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0.04, 0.05, 0.07, 0.8)

        MouseArea {
            anchors.fill: parent
            onClicked: dialog.close()
        }
    }

    // Centered Dialog Card
    Rectangle {
        id: card
        anchors.centerIn: parent
        width: 440
        height: cardContent.height + 40
        radius: dialog.isLiquidGlass ? 24 : 20
        color: dialog.isLiquidGlass
            ? (dialog.isDarkScheme ? Qt.rgba(0.08, 0.11, 0.17, 0.52) : Qt.rgba(0.95, 0.98, 1.0, 0.68))
            : Qt.rgba(0.08, 0.09, 0.13, 0.98)
        border.color: dialog.isLiquidGlass ? Qt.rgba(1, 1, 1, 0.34) : Qt.rgba(1, 1, 1, 0.12)
        border.width: 1
        clip: true

        Rectangle {
            visible: dialog.isLiquidGlass
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: Math.round(parent.height * 0.42)
            radius: parent.radius
            bottomLeftRadius: 0
            bottomRightRadius: 0
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.16) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        // Prevent clicks inside card from closing modal
        MouseArea {
            anchors.fill: parent
            onClicked: (mouse) => mouse.accepted = true
        }

        Column {
            id: cardContent
            anchors.top: parent.top
            anchors.topMargin: 20
            anchors.left: parent.left
            anchors.leftMargin: 22
            anchors.right: parent.right
            anchors.rightMargin: 22
            spacing: 16

            // Header Row
            Item {
                width: parent.width
                height: 24

                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    Text {
                        text: "WALLPAPER MANAGER"
                        font.family: "JetBrains Mono, monospace"
                        font.pixelSize: 11
                        font.bold: true
                        font.letterSpacing: 1.5
                        color: "#94a3b8"
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                // Close Button
                Rectangle {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: 24
                    height: 24
                    radius: 12
                    color: closeMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.1) : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: "✕"
                        font.pixelSize: 12
                        color: closeMouse.containsMouse ? "#ffffff" : "#64748b"
                    }

                    MouseArea {
                        id: closeMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: dialog.close()
                    }
                }
            }

            // Preview Thumbnail
            Rectangle {
                width: parent.width
                height: 160
                radius: 12
                color: "#161822"
                clip: true
                border.color: Qt.rgba(1, 1, 1, 0.08)
                border.width: 1

                Image {
                    anchors.fill: parent
                    source: dialog.targetItem ? (dialog.targetItem.thumbUrl || ("file://" + dialog.targetItem.path)) : ""
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }

                // Bottom Metadata Strip
                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 32
                    color: Qt.rgba(0.05, 0.06, 0.09, 0.85)

                    Row {
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8

                        // Resolution Pill
                        Rectangle {
                            height: 18
                            width: resText.width + 10
                            radius: 4
                            color: Qt.rgba(1, 1, 1, 0.1)
                            anchors.verticalCenter: parent.verticalCenter

                            Text {
                                id: resText
                                anchors.centerIn: parent
                                text: dialog.targetItem ? (dialog.targetItem.resolution || "") : ""
                                font.family: "JetBrains Mono, monospace"
                                font.pixelSize: 10
                                color: "#e2e8f0"
                            }
                        }

                        // Size Pill
                        Rectangle {
                            height: 18
                            width: sizeText.width + 10
                            radius: 4
                            color: Qt.rgba(1, 1, 1, 0.1)
                            anchors.verticalCenter: parent.verticalCenter

                            Text {
                                id: sizeText
                                anchors.centerIn: parent
                                text: dialog.targetItem ? (dialog.targetItem.size || "") : ""
                                font.family: "JetBrains Mono, monospace"
                                font.pixelSize: 10
                                color: "#94a3b8"
                            }
                        }

                        // Video Indicator
                        Rectangle {
                            height: 18
                            width: 54
                            radius: 4
                            color: Qt.rgba(0.13, 0.72, 0.81, 0.25)
                            visible: dialog.targetItem && dialog.targetItem.isVideo
                            anchors.verticalCenter: parent.verticalCenter

                            Text {
                                anchors.centerIn: parent
                                text: "VIDEO"
                                font.family: "JetBrains Mono, monospace"
                                font.pixelSize: 9
                                font.bold: true
                                color: "#22b8cf"
                            }
                        }
                    }
                }
            }

            // Rename Section
            Column {
                width: parent.width
                spacing: 6

                Text {
                    text: "FILE NAME"
                    font.family: "JetBrains Mono, monospace"
                    font.pixelSize: 10
                    font.bold: true
                    color: "#64748b"
                }

                Rectangle {
                    width: parent.width
                    height: 40
                    radius: 10
                    color: Qt.rgba(0.12, 0.14, 0.20, 0.9)
                    border.color: nameInput.activeFocus ? "#38bdf8" : Qt.rgba(1, 1, 1, 0.12)
                    border.width: nameInput.activeFocus ? 2 : 1

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 6

                        TextInput {
                            id: nameInput
                            width: parent.width - extLabel.width - 6
                            anchors.verticalCenter: parent.verticalCenter
                            font.family: "JetBrains Mono, monospace"
                            font.pixelSize: 13
                            color: "#f8fafc"
                            selectionColor: "#2563eb"
                            selectedTextColor: "#ffffff"
                            selectByMouse: true
                            clip: true

                            onAccepted: dialog.confirmRename()
                            Keys.onEscapePressed: dialog.close()
                        }

                        Text {
                            id: extLabel
                            anchors.verticalCenter: parent.verticalCenter
                            text: dialog.targetItem ? (dialog.targetItem.ext || "") : ""
                            font.family: "JetBrains Mono, monospace"
                            font.pixelSize: 12
                            color: "#64748b"
                        }
                    }
                }
            }

            // Action Buttons
            Item {
                width: parent.width
                height: 38

                // Delete Button (Left side)
                Rectangle {
                    id: deleteBtn
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: deleteRow.width + 24
                    height: 36
                    radius: 10
                    color: dialog.confirmDelete ? Qt.rgba(0.9, 0.1, 0.1, 0.4) : (delMouse.containsMouse ? Qt.rgba(0.85, 0.2, 0.2, 0.22) : Qt.rgba(0.8, 0.2, 0.2, 0.12))
                    border.color: dialog.confirmDelete ? "#ef4444" : (delMouse.containsMouse ? "#f87171" : Qt.rgba(0.9, 0.25, 0.25, 0.35))
                    border.width: 1

                    Row {
                        id: deleteRow
                        anchors.centerIn: parent

                        Text {
                            text: "DELETE"
                            font.family: "JetBrains Mono, monospace"
                            font.pixelSize: 11
                            font.bold: true
                            color: "#f87171"
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: delMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (!dialog.targetItem) return;
                            dialog.deleteRequested(dialog.targetItem);
                            dialog.close();
                        }
                    }
                }

                // Right Buttons (Cancel & Save)
                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 10

                    // Cancel Button
                    Rectangle {
                        width: cancelText.width + 24
                        height: 36
                        radius: 10
                        color: cancelMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.1) : Qt.rgba(1, 1, 1, 0.05)
                        border.color: Qt.rgba(1, 1, 1, 0.1)
                        border.width: 1

                        Text {
                            id: cancelText
                            anchors.centerIn: parent
                            text: "CANCEL"
                            font.family: "JetBrains Mono, monospace"
                            font.pixelSize: 11
                            font.bold: true
                            color: cancelMouse.containsMouse ? "#ffffff" : "#94a3b8"
                        }

                        MouseArea {
                            id: cancelMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: dialog.close()
                        }
                    }

                    // Save Button
                    Rectangle {
                        width: saveText.width + 26
                        height: 36
                        radius: 10
                        color: saveMouse.containsMouse ? "#2563eb" : "#1d4ed8"
                        border.color: saveMouse.containsMouse ? "#60a5fa" : Qt.rgba(1, 1, 1, 0.15)
                        border.width: 1

                        Text {
                            id: saveText
                            anchors.centerIn: parent
                            text: "SAVE"
                            font.family: "JetBrains Mono, monospace"
                            font.pixelSize: 11
                            font.bold: true
                            color: "#ffffff"
                        }

                        MouseArea {
                            id: saveMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: dialog.confirmRename()
                        }
                    }
                }
            }
        }
    }
}
