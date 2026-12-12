pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.SystemTray
import "../services"
import "../widgets"

/**
 * SystemTrayWidget.qml — Quasar StatusNotifierItem (SNI) Tray
 *
 * Implements:
 * - Dynamic tracking of SystemTray.items
 * - Interactive RippleButton wrappers for each tray icon
 * - Left-click item.activate() / secondaryActivate()
 * - Right-click menu secondary activate
 * - Wheel scrolling support
 * - Graceful fallback when empty
 */
Item {
    id: root

    readonly property bool hasItems: (typeof SystemTray !== "undefined") && (SystemTray.items !== null) && (SystemTray.items.count > 0)

    visible: hasItems
    implicitHeight: trayRow.implicitHeight
    implicitWidth: hasItems ? trayRow.implicitWidth : 0

    RowLayout {
        id: trayRow
        anchors.centerIn: parent
        spacing: AppearanceService.spacing.tight

        Repeater {
            model: (typeof SystemTray !== "undefined" && SystemTray.items) ? SystemTray.items : []

            delegate: RippleButton {
                id: trayItemDelegate
                required property var modelData
                required property int index

                readonly property string iconSource: {
                    if (!modelData || !modelData.icon) return "";
                    const iconName = String(modelData.icon);
                    if (iconName.startsWith("/") || iconName.startsWith("file://") || iconName.startsWith("image://")) {
                        return (iconName.startsWith("file://") || iconName.startsWith("image://")) ? iconName : "file://" + iconName;
                    }
                    return Quickshell.iconPath(iconName);
                }

                implicitWidth: 24
                implicitHeight: 24
                Layout.preferredWidth: 24
                Layout.preferredHeight: 24

                colBackground: "transparent"
                colBackgroundHover: Qt.alpha(AppearanceService.colSurfaceContainerHighest, 0.85)
                buttonRadius: AppearanceService.rounding.small
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

                // Tray Item Icon
                Image {
                    id: trayIcon
                    anchors.centerIn: parent
                    width: 16
                    height: 16
                    source: trayItemDelegate.iconSource
                    fillMode: Image.PreserveAspectFit
                    visible: status === Image.Ready
                }

                // Fallback glyph if icon not loaded
                Text {
                    anchors.centerIn: parent
                    text: "⚙"
                    font.family: AppearanceService.fontFamily
                    font.pixelSize: AppearanceService.fontSize.small
                    color: AppearanceService.colOnSurfaceVariant
                    visible: trayIcon.status !== Image.Ready
                }

                onClicked: (mouse) => {
                    if (!trayItemDelegate.modelData) return;
                    if (mouse && mouse.button === Qt.RightButton) {
                        if (typeof trayItemDelegate.modelData.secondaryActivate === "function") {
                            trayItemDelegate.modelData.secondaryActivate();
                        }
                    } else {
                        if (trayItemDelegate.modelData.onlyMenu && trayItemDelegate.modelData.hasMenu) {
                            if (typeof trayItemDelegate.modelData.secondaryActivate === "function") {
                                trayItemDelegate.modelData.secondaryActivate();
                            }
                        } else if (typeof trayItemDelegate.modelData.activate === "function") {
                            trayItemDelegate.modelData.activate();
                        }
                    }
                }

                onRightClicked: {
                    if (trayItemDelegate.modelData && typeof trayItemDelegate.modelData.secondaryActivate === "function") {
                        trayItemDelegate.modelData.secondaryActivate();
                    }
                }

                onWheel: (wheel) => {
                    if (trayItemDelegate.modelData && typeof trayItemDelegate.modelData.scroll === "function") {
                        trayItemDelegate.modelData.scroll(wheel.angleDelta.y, false);
                    }
                }
            }
        }
    }
}

