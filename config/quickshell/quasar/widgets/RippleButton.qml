pragma ComponentBehavior: Bound

import QtQuick
import "../services"

/**
 * RippleButton.qml — Quasar Material Design Ripple Button
 *
 * Lightweight, zero-dependency button with expanding circular ripple wave,
 * smooth color transition, customizable radii, and hover states.
 */
Rectangle {
    id: root

    property color colBackground: AppearanceService.colSurfaceContainerLow
    property color colBackgroundHover: AppearanceService.colSurfaceContainerHigh
    property color colRipple: Qt.rgba(1, 1, 1, 0.20)
    property int buttonRadius: AppearanceService.rounding.small
    property bool pointingHandCursor: true

    property var acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    property alias containsMouse: mouseArea.containsMouse
    property alias pressed: mouseArea.pressed

    default property alias content: contentItem.data

    signal clicked(var mouse)
    signal rightClicked()
    signal wheel(var wheel)
    signal wheelScrolled(var wheel)


    radius: buttonRadius
    color: mouseArea.containsMouse ? colBackgroundHover : colBackground
    clip: true

    Behavior on color {
        ColorAnimation { duration: 120 }
    }

    property real clickX: 0
    property real clickY: 0

    // Ripple wave layer (Z: 1)
    Rectangle {
        id: ripple
        z: 1
        x: root.clickX - (width / 2)
        y: root.clickY - (height / 2)
        width: 0
        height: 0
        radius: width / 2
        color: root.colRipple
        opacity: 0

        ParallelAnimation {
            id: rippleAnim

            NumberAnimation {
                target: ripple
                property: "width"
                from: 0
                to: Math.max(root.width, root.height) * 2.6
                duration: 360
                easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: ripple
                property: "height"
                from: 0
                to: Math.max(root.width, root.height) * 2.6
                duration: 360
                easing.type: Easing.OutCubic
            }
            SequentialAnimation {
                NumberAnimation {
                    target: ripple
                    property: "opacity"
                    from: 0.75
                    to: 0.75
                    duration: 0
                }
                NumberAnimation {
                    target: ripple
                    property: "opacity"
                    to: 0.0
                    duration: 300
                    easing.type: Easing.OutQuad
                }
            }
        }
    }

    // Children content container (Z: 2)
    Item {
        id: contentItem
        z: 2
        anchors.fill: parent
    }

    // Mouse Interaction (Z: 3)
    MouseArea {
        id: mouseArea
        z: 3
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: root.acceptedButtons
        cursorShape: root.pointingHandCursor ? Qt.PointingHandCursor : Qt.ArrowCursor

        onClicked: (mouse) => {
            root.clickX = mouse.x;
            root.clickY = mouse.y;
            rippleAnim.restart();
            if (mouse.button === Qt.RightButton) {
                root.rightClicked();
            }
            root.clicked(mouse);
        }

        onWheel: (wheel) => {
            root.wheel(wheel);
            root.wheelScrolled(wheel);
        }
    }
}
