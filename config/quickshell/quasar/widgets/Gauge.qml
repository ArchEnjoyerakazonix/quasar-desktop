pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import "../services"

/**
 * Gauge.qml — one reading as an arc.
 *
 * A 270° dial rather than a full ring: the gap at the bottom gives the eye a
 * start and an end, so "nearly full" is distinguishable from "just started"
 * without reading the number. The track is always drawn, so an idle gauge
 * still looks like an instrument rather than a missing one.
 *
 * The arc is stroked with the curve renderer, which is analytic -- it stays
 * smooth at any size and does not need to be re-tessellated as the value moves.
 */
Item {
    id: root

    /// 0..1. Values outside the range are clamped rather than drawn wrong.
    property real value: 0
    property string label: ""
    /// What goes in the middle. Empty falls back to the value as a percentage.
    property string readout: ""
    property color accent: AppearanceService.colPrimary
    property real thickness: 6

    implicitWidth: 74
    implicitHeight: 74

    readonly property real _clamped: Math.max(0, Math.min(1, root.value))
    readonly property real _span: 270
    readonly property real _start: 135   // bottom-left, sweeping clockwise

    Shape {
        anchors.fill: parent
        anchors.margins: root.thickness / 2
        preferredRendererType: Shape.CurveRenderer
        asynchronous: false

        // Track
        ShapePath {
            fillColor: "transparent"
            strokeColor: AppearanceService.colSurfaceContainerHighest
            strokeWidth: root.thickness
            capStyle: ShapePath.RoundCap

            PathAngleArc {
                centerX: (root.width - root.thickness) / 2
                centerY: (root.height - root.thickness) / 2
                radiusX: (Math.min(root.width, root.height) - root.thickness) / 2
                radiusY: radiusX
                startAngle: root._start
                sweepAngle: root._span
            }
        }

        // Value
        ShapePath {
            fillColor: "transparent"
            strokeColor: root.accent
            strokeWidth: root.thickness
            capStyle: ShapePath.RoundCap

            PathAngleArc {
                id: valueArc
                centerX: (root.width - root.thickness) / 2
                centerY: (root.height - root.thickness) / 2
                radiusX: (Math.min(root.width, root.height) - root.thickness) / 2
                radiusY: radiusX
                startAngle: root._start
                sweepAngle: root._clamped * root._span

                Behavior on sweepAngle {
                    NumberAnimation {
                        duration: AppearanceService.anim.slow
                        easing.type: Easing.Bezier
                        easing.bezierCurve: AppearanceService.anim.emphasizedCurve
                    }
                }
            }
        }
    }

    Column {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -2
        spacing: 0

        StyledText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.readout !== "" ? root.readout : Math.round(root._clamped * 100) + "%"
            // Digits in the monospace face so the dial does not jitter as the
            // number changes width.
            font.family: AppearanceService.fontFamilyMono
            font.pixelSize: AppearanceService.fontSize.normal
            font.weight: AppearanceService.fontWeight.itemStrong
            color: AppearanceService.colOnSurface
        }

        StyledText {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: root.label !== ""
            text: root.label
            font.pixelSize: AppearanceService.fontSize.tiny
            color: AppearanceService.colOnSurfaceVariant
        }
    }
}
