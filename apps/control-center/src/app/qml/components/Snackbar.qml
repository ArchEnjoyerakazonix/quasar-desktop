import QtQuick
import QtQuick.Controls.Basic
import Quasar.App
import Quasar.Core

// Всплывашка внизу экрана. Показывается только на ошибках.
//
// Раньше она всплывала на каждое изменение — «Animation curve changed» после
// каждого щелчка по списку. Подтверждать то, что человек только что сделал
// сам и видит на экране, незачем.
//
// А вот сбой показать больше негде: настройка, которая не применилась, иначе
// не скажет об этом никак. Сегодня ровно так и вышло — вся страница эффектов
// молча не работала, потому что жаловаться ей было некуда.
//
// Ctrl+Z и Ctrl+Shift+Z живут здесь же и работают всегда, видна всплывашка
// или нет.
Item {
    id: root

    parent: Overlay.overlay
    anchors.fill: parent
    // Only the card takes input; the rest of the window stays clickable.
    visible: card.opacity > 0.01

    Rectangle {
        id: card

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Settings.snackbarVisible ? 28 : 8

        width: Math.min(row.implicitWidth + 32, root.width - 48)
        height: 52
        radius: Theme.radiusControl
        color: Settings.snackbarIsError ? Theme.errorContainer : Theme.inverseSurface
        opacity: (Settings.snackbarVisible && Settings.snackbarIsError) ? 1 : 0

        layer.enabled: !Theme.reduceTransparency
        antialiasing: true

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.reduceMotion ? 0 : Theme.durationShort
                easing.type: Easing.OutCubic
            }
        }
        Behavior on anchors.bottomMargin {
            NumberAnimation {
                duration: Theme.reduceMotion ? 0 : Theme.durationMedium
                easing.type: Easing.OutCubic
            }
        }

        Row {
            id: row
            anchors.centerIn: parent
            spacing: 16

            Text {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, root.width - 220)
                elide: Text.ElideRight
                text: Settings.snackbarText
                color: Settings.snackbarIsError ? Theme.error : Theme.inverseOnSurface
                font.pixelSize: Theme.fsBody
            }

            GfButton {
                anchors.verticalCenter: parent.verticalCenter
                visible: Settings.canUndo && !Settings.snackbarIsError
                flat: true
                text: qsTr("Undo")
                onClicked: Settings.undo()

                contentItem: Text {
                    text: parent.text
                    color: Theme.inversePrimary
                    font.pixelSize: Theme.fsBody
                    font.weight: Font.DemiBold
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                background: Rectangle {
                    radius: Theme.radiusCard
                    color: parent.hovered ? Qt.rgba(1, 1, 1, 0.10) : "transparent"
                }
            }

            GfButton {
                anchors.verticalCenter: parent.verticalCenter
                flat: true
                text: "x"
                onClicked: Settings.dismissSnackbar()

                contentItem: Text {
                    text: parent.text
                    color: Settings.snackbarIsError ? Theme.error : Theme.inverseOnSurface
                    opacity: 0.7
                    font.pixelSize: Theme.fsCaption
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                background: null
            }
        }
    }

    // Ctrl+Z works anywhere in the window, snackbar visible or not.
    Shortcut {
        sequences: [StandardKey.Undo]
        enabled: Settings.canUndo
        onActivated: Settings.undo()
    }
    Shortcut {
        sequences: [StandardKey.Redo]
        enabled: Settings.canRedo
        onActivated: Settings.redo()
    }
}
