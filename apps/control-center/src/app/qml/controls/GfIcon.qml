// qml/controls/GfIcon.qml
import QtQuick
import QtQuick.Controls
import QtQuick.Effects

Item {
    id: root
    property string name: ""
    property int size: 24
    property color color: "white"

    implicitWidth: size
    implicitHeight: size
    
    // We no longer need the unicode mapper because all icons in pages.json
    // are now native Lucide names (e.g. "home", "display").
    property string resolvedName: name

    Image {
        id: img
        source: {
            if (!resolvedName) return "";
            return "qrc:/qt/qml/Quasar/App/icons/" + resolvedName + ".svg"
        }
        sourceSize: Qt.size(Math.max(size * 4, 96), Math.max(size * 4, 96))
        mipmap: true
        smooth: true
        visible: false
    }

    MultiEffect {
        anchors.fill: parent
        source: img
        colorization: 1.0
        colorizationColor: root.color
    }
}
