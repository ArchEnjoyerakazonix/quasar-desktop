import QtQuick
import QtQuick.Controls
import Qt5Compat.GraphicalEffects

Item {
    id: tile
    width: 340
    height: 200

    property var itemData: null
    property bool isFocused: false
    property bool isLiquidGlass: false
    property string thumbUrl: itemData ? itemData.thumbUrl : ""

    signal auditionRequested()
    signal applyRequested()
    signal manageRequested()

    scale: isFocused ? 1.08 : (tileMouse.containsMouse ? 1.03 : 1.0)
    opacity: isFocused ? 1.0 : (tileMouse.containsMouse ? 0.95 : 0.72)
    z: isFocused ? 50 : (tileMouse.containsMouse ? 20 : 1)

    Behavior on scale {
        NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
    }
    Behavior on opacity {
        NumberAnimation { duration: 180; easing.type: Easing.OutQuad }
    }

    // Mask for clean antialiased rounded corners
    Rectangle {
        id: maskRect
        anchors.fill: parent
        radius: 16
        visible: false
    }

    // Wallpaper Thumbnail Source
    Image {
        id: thumbImage
        anchors.fill: parent
        source: tile.thumbUrl
        sourceSize.width: 680
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: false
    }

    // Rendered masked card
    OpacityMask {
        anchors.fill: parent
        source: thumbImage
        maskSource: maskRect
    }

    // Border and focus accent outline
    Rectangle {
        anchors.fill: parent
        radius: 16
        color: "transparent"
        border.color: tile.isLiquidGlass
            ? (tile.isFocused ? "#64D2FF" : (tileMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.55) : Qt.rgba(1, 1, 1, 0.28)))
            : (tile.isFocused ? "#38bdf8" : (tileMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.3) : Qt.rgba(1, 1, 1, 0.08)))
        border.width: tile.isFocused ? 2 : 1
    }

    // Subtle ⋯ pill for discoverability
    Rectangle {
        id: manageBtn
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: 10
        width: 28
        height: 28
        radius: 14
        color: btnMouse.containsMouse ? Qt.rgba(0.12, 0.14, 0.20, 0.95) : Qt.rgba(0.08, 0.09, 0.14, 0.75)
        border.color: Qt.rgba(1, 1, 1, 0.15)
        border.width: 1
        visible: tile.isFocused || tileMouse.containsMouse
        z: 60

        Text {
            anchors.centerIn: parent
            text: "⋯"
            font.pixelSize: 14
            color: btnMouse.containsMouse ? "#ffffff" : "#94a3b8"
        }

        MouseArea {
            id: btnMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: (mouse) => {
                mouse.accepted = true;
                clickTimer.stop();
                tile.manageRequested();
            }
        }
    }

    Timer {
        id: clickTimer
        interval: 380
        repeat: false
        onTriggered: {
            if (tile.isFocused) {
                tile.applyRequested();
            }
        }
    }

    // Interactive Mouse Area
    MouseArea {
        id: tileMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton

        onClicked: (mouse) => {
            if (mouse.button === Qt.RightButton) {
                clickTimer.stop();
                tile.manageRequested();
            } else {
                if (tile.isFocused) {
                    clickTimer.restart();
                } else {
                    tile.auditionRequested();
                }
            }
        }

        onDoubleClicked: (mouse) => {
            if (mouse.button === Qt.LeftButton) {
                clickTimer.stop();
                tile.manageRequested();
            }
        }
    }
}

