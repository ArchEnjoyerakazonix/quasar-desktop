pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../../services"
import "../../widgets"

/**
 * KeyboardPopover.qml — which layout is on, and the rest to choose from.
 *
 * The little keyboard is not decoration: the top row is where layouts differ
 * most, so seeing it is faster than reading a locale name you half remember.
 */
ReadoutPopover {
    id: root

    symbol: "keyboard"
    title: LocaleService.t("popover.kbd.title", "Keyboard layout")
    accent: AppearanceService.colSecondary
    caption: KeyboardService.activeKeymap
    headline: KeyboardService.shortName

    onOpenChanged: if (open) KeyboardService.refresh()

    readonly property var topRow: {
        const code = String(KeyboardService.layouts[KeyboardService.activeIndex] || "us").toLowerCase();
        if (code.indexOf("ru") !== -1)
            return ["Й","Ц","У","К","Е","Н","Г","Ш","Щ","З","Х"];
        if (code.indexOf("de") !== -1)
            return ["Q","W","E","R","T","Z","U","I","O","P","Ü"];
        if (code.indexOf("fr") !== -1)
            return ["A","Z","E","R","T","Y","U","I","O","P"];
        if (code.indexOf("ua") !== -1)
            return ["Й","Ц","У","К","Е","Н","Г","Ш","Щ","З","Х"];
        return ["Q","W","E","R","T","Y","U","I","O","P"];
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 3

        Repeater {
            model: [root.topRow, ["A","S","D","F","G","H","J","K","L"], ["Z","X","C","V","B","N","M"]]

            RowLayout {
                required property var modelData
                required property int index
                Layout.fillWidth: true
                Layout.leftMargin: index * 7
                Layout.rightMargin: index * 3
                spacing: 3

                Repeater {
                    model: modelData

                    Rectangle {
                        required property string modelData
                        Layout.fillWidth: true
                        implicitHeight: 22
                        radius: 5
                        color: AppearanceService.colSurfaceContainerHighest

                        StyledText {
                            anchors.centerIn: parent
                            text: modelData
                            font.family: AppearanceService.fontFamilyMono
                            font.pixelSize: AppearanceService.fontSize.tiny
                            color: AppearanceService.colOnSurfaceVariant
                        }
                    }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.leftMargin: 24
            Layout.rightMargin: 24
            implicitHeight: 20
            radius: 5
            color: Qt.alpha(AppearanceService.colPrimary, 0.18)
        }
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 1
        color: AppearanceService.colOutlineVariant
    }

    Repeater {
        model: KeyboardService.layouts

        Rectangle {
            required property string modelData
            required property int index
            readonly property bool isActive: index === KeyboardService.activeIndex

            Layout.fillWidth: true
            implicitHeight: 30
            radius: 8
            color: isActive ? Qt.alpha(AppearanceService.colPrimary, 0.16)
                 : layoutHover.hovered ? Qt.alpha(AppearanceService.colOnSurface, 0.08)
                 : "transparent"
            Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 8

                StyledText {
                    Layout.fillWidth: true
                    text: KeyboardService.formatLayoutName(modelData)
                    font.family: AppearanceService.fontFamilyMono
                    font.pixelSize: AppearanceService.fontSize.small
                    color: parent.parent.isActive ? AppearanceService.colOnSurface
                                                  : AppearanceService.colOnSurfaceVariant
                }

                StyledText {
                    visible: parent.parent.isActive
                    text: "✓"
                    font.pixelSize: AppearanceService.fontSize.small
                    color: AppearanceService.colPrimary
                }
            }

            HoverHandler { id: layoutHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: KeyboardService.select(index) }
        }

    }
}
