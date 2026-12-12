import QtQuick
import QtQuick.Layouts
import "../services"

// Hairline separator with soft fade-out at both ends.
Item {
    Layout.fillWidth: true
    implicitHeight: 7

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: 6
        anchors.rightMargin: 6
        height: 1
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop { position: 0.18; color: Qt.alpha(AppearanceService.colOutlineVariant, 0.40) }
            GradientStop { position: 0.82; color: Qt.alpha(AppearanceService.colOutlineVariant, 0.40) }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }
}
