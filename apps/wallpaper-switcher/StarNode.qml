import QtQuick
import QtQuick.Controls

Item {
    id: star
    width: isFocused ? 110 : (isHub ? 36 : 22)
    height: width

    property var wallpaperData: null
    property bool isHub: false
    property bool isFocused: false
    property color starColor: (wallpaperData && wallpaperData.color) ? wallpaperData.color : "#00f0ff"
    property string starLabel: (wallpaperData && wallpaperData.cluster) ? wallpaperData.cluster : ""

    signal selected()
    signal focused()

    Behavior on width {
        NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 1.4 }
    }

    // Outer Ambient Glow
    Rectangle {
        anchors.centerIn: parent
        width: parent.width * (star.isFocused ? 1.4 : 1.8)
        height: width
        radius: width / 2
        color: star.starColor
        opacity: star.isFocused ? 0.45 : (star.isHub ? 0.35 : 0.2)

        Behavior on opacity { NumberAnimation { duration: 180 } }
    }

    // Star Spikes (4-point cross flare)
    Item {
        anchors.centerIn: parent
        width: parent.width * 1.6
        height: width
        visible: !star.isFocused

        Rectangle {
            anchors.centerIn: parent
            width: parent.width
            height: star.isHub ? 2 : 1
            color: star.starColor
            opacity: 0.7
        }
        Rectangle {
            anchors.centerIn: parent
            width: star.isHub ? 2 : 1
            height: parent.height
            color: star.starColor
            opacity: 0.7
        }
    }

    // Central Body (Hexagon / Circle)
    Rectangle {
        id: body
        anchors.fill: parent
        radius: star.isFocused ? (width / 2) : (star.isHub ? 6 : width / 2)
        color: star.isFocused ? "#080c1a" : "#ffffff"
        border.color: star.starColor
        border.width: star.isFocused ? 2.5 : (star.isHub ? 2 : 1)
        clip: true

        // Live preview when focused
        Image {
            id: previewImage
            anchors.fill: parent
            source: (star.isFocused && star.wallpaperData) ? star.wallpaperData.thumbUrl : ""
            fillMode: Image.PreserveAspectCrop
            visible: star.isFocused && status === Image.Ready
            opacity: 0.92
        }

        // Inner core point
        Rectangle {
            anchors.centerIn: parent
            width: star.isHub ? 8 : 4
            height: width
            radius: width / 2
            color: "#ffffff"
            visible: !star.isFocused
        }
    }

    // Floating Label
    Text {
        anchors.top: parent.bottom
        anchors.topMargin: star.isFocused ? 8 : 4
        anchors.horizontalCenter: parent.horizontalCenter
        text: star.isFocused ? (star.wallpaperData ? star.wallpaperData.name : "") : star.starLabel
        font.family: "monospace"
        font.pixelSize: star.isFocused ? 11 : 9
        font.bold: star.isFocused || star.isHub
        color: star.isFocused ? "#ffffff" : "#88a0c0"
        opacity: star.isFocused ? 1.0 : 0.8
        elide: Text.ElideRight
        maximumLineCount: 1
    }

    // Mouse Interaction
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onEntered: star.focused()
        onClicked: star.selected()
    }
}
