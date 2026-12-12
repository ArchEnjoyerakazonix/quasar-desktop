pragma ComponentBehavior: Bound

import QtQuick
import "../services"

/**
 * MeterBar.qml — a quantity split into named parts, on one track.
 *
 * Memory is the case that needs it: "used" alone is a lie, because the page
 * cache is both in use and available the moment anything asks. Segments let a
 * readout say that without a paragraph.
 */
Item {
    id: root

    /// [{ fraction: 0..1, color: c, label: "" }] — drawn left to right.
    property var segments: []
    property real thickness: 8
    property color trackColor: AppearanceService.colSurfaceContainerHighest

    implicitHeight: root.thickness

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: root.trackColor
    }

    Item {
        anchors.fill: parent
        // Round the ends of the run as a whole, not of each segment: they are
        // parts of one quantity, not separate bars that happen to touch.
        layer.enabled: true
        layer.smooth: true

        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: "transparent"
            clip: true

            Row {
                anchors.fill: parent
                spacing: 0

                Repeater {
                    model: root.segments

                    Rectangle {
                        required property var modelData
                        width: root.width * Math.max(0, Math.min(1, modelData.fraction))
                        height: root.height
                        color: modelData.color

                        Behavior on width {
                            NumberAnimation {
                                duration: AppearanceService.anim.slow
                                easing.type: Easing.Bezier
                                easing.bezierCurve: AppearanceService.anim.emphasizedCurve
                            }
                        }
                    }
                }
            }
        }
    }
}
