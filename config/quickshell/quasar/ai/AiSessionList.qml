pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../services"

/**
 * AiSessionList.qml — прошлые разговоры агента в этом каталоге.
 *
 * Список берётся из хранилища самого агента, а не из нашего: своей истории у
 * виджета нет намеренно, и заводить вторую значило бы разойтись с первой на
 * первом же сбое.
 */
ColumnLayout {
    id: root

    spacing: 8
    signal picked(string sessionId)
    signal dismissed()

    property var m_rows: []

    function reload(): void {
        root.m_rows = [];
        scan.running = false;
        scan.running = true;
    }

    Process {
        id: scan
        command: ["python3",
                  Quickshell.env("HOME")
                  + "/.config/quickshell/quasar/scripts/ai-list-sessions.py",
                  AiService.modeId, AiService.cwd]
        stdout: SplitParser {
            splitMarker: "\n"
            onRead: (line) => {
                const parts = String(line).split("\t");
                if (parts.length < 3)
                    return;
                root.m_rows = root.m_rows.concat([{
                    id: parts[0], when: parts[1], title: parts[2]
                }]);
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        Text {
            Layout.fillWidth: true
            text: "Past conversations in this folder"
            color: AppearanceService.colOnSurface
            font.family: AppearanceService.fontFamily
            font.pixelSize: 13
            font.weight: Font.Medium
        }

        Text {
            text: "×"
            color: AppearanceService.colOnSurfaceVariant
            font.family: AppearanceService.fontFamily
            font.pixelSize: 16

            MouseArea {
                anchors.fill: parent
                anchors.margins: -6
                cursorShape: Qt.PointingHandCursor
                onClicked: root.dismissed()
            }
        }
    }

    ListView {
        id: list
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        spacing: 3
        model: root.m_rows

        delegate: Rectangle {
            id: row
            required property var modelData

            width: list.width
            height: 40
            radius: 7
            color: rowHover.hovered ? Qt.alpha(AppearanceService.colOnSurface, 0.10)
                                    : Qt.alpha(AppearanceService.colOnSurface, 0.05)

            ColumnLayout {
                anchors.fill: parent
                anchors.leftMargin: 9
                anchors.rightMargin: 9
                anchors.topMargin: 4
                anchors.bottomMargin: 4
                spacing: 0

                Text {
                    Layout.fillWidth: true
                    text: row.modelData.title
                    elide: Text.ElideRight
                    color: AppearanceService.colOnSurface
                    font.family: AppearanceService.fontFamily
                    font.pixelSize: 12
                }

                Text {
                    Layout.fillWidth: true
                    text: row.modelData.when
                    color: AppearanceService.colOnSurfaceVariant
                    font.family: AppearanceService.fontFamily
                    font.pixelSize: 10
                }
            }

            HoverHandler { id: rowHover }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.picked(row.modelData.id)
            }
        }
    }

    // Пусто бывает по двум разным причинам, и человеку важно знать, по какой.
    Text {
        visible: root.m_rows.length === 0
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        text: AiService.canResume
            ? "Nothing here yet — conversations appear once you have had one in this folder."
            : "This agent keeps its history inside its own protocol, so there is no list to show. "
              + "Continue still works where the agent offers it."
        color: AppearanceService.colOnSurfaceVariant
        font.family: AppearanceService.fontFamily
        font.pixelSize: 12
    }
}
