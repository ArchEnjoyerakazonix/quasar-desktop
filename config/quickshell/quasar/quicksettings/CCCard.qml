pragma ComponentBehavior: Bound

// ─────────────────────────────────────────────────────────────────────────────
//  CCCard — level-2 card ("module") inside the Control Center panel.
//  Translucent fill + 1px hairline + 14px corner radius.
//
//  Usage:
//      CCCard {
//          Layout.fillWidth: true
//          contentItem: col                 // drives implicit height
//          ColumnLayout {
//              id: col
//              anchors.left: parent.left
//              anchors.right: parent.right
//              anchors.top: parent.top
//          }
//      }
// ─────────────────────────────────────────────────────────────────────────────

import QtQuick
import "../services"
import "../widgets"

Rectangle {
    id: card

    default property alias content: holder.data

    // Item used to compute the implicit size (usually the inner layout)
    property Item contentItem: null
    property int padding: CCTheme.cardPadding
    property bool interactive: false
    property bool hovered: false
    property string title: ""

    radius: CCTheme.cardRadius
    antialiasing: true
    clip: true
    border.width: 1
    border.color: AppearanceService.isLiquidGlass
        ? AppearanceService.glassRimSoft
        : (AppearanceService.isDark ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.06))

    color: card.interactive && card.hovered ? CCTheme.cardBgHover : CCTheme.cardBg

    LiquidGlassOverlay {
        radius: card.radius
        sheenOpacity: 0.12
        showBorder: false
    }

    implicitWidth: (card.contentItem ? card.contentItem.implicitWidth : holder.childrenRect.width)
                   + card.padding * 2
    implicitHeight: (card.contentItem ? card.contentItem.implicitHeight : holder.childrenRect.height)
                    + card.padding * 2

    Behavior on color {
        ColorAnimation { duration: CCTheme.durFast }
    }

    Item {
        id: holder
        anchors.fill: parent
        anchors.margins: card.padding
    }
}
