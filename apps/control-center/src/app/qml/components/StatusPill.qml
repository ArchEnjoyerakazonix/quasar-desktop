import QtQuick
import Quasar.App

/// Small state badge: "Connected", "Not supported", "Experimental".
/// `tone` is semantic, so the colours follow the theme instead of being spelled
/// out again in every page.
Rectangle {
    id: pill

    property string text: ""
    property string tone: "neutral"   // neutral | success | warning | danger | accent

    readonly property color _fg: tone === "success" ? Theme.success
                               : tone === "warning" ? Theme.warning
                               : tone === "danger"  ? Theme.danger
                               : tone === "accent"  ? Theme.primary
                                                    : Theme.onSurfaceVariantColor

    implicitWidth: label.implicitWidth + 20
    implicitHeight: 22
    radius: height / 2
    color: tone === "neutral" ? Theme.surfaceContainerHighest
                              : Qt.rgba(_fg.r, _fg.g, _fg.b, 0.15)

    Text {
        id: label
        anchors.centerIn: parent
        text: pill.text
        color: pill._fg
        font.pixelSize: Theme.fsSmall
        font.weight: Font.DemiBold
    }
}
