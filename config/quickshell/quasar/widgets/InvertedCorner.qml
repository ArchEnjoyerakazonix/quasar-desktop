pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes

/**
 * InvertedCorner.qml — a concave fillet that welds two surfaces together.
 *
 * Where a panel meets the bar, a plain rounded rect reads as a separate window
 * floating below a strip. This piece fills the outside of that junction with
 * the panel's own colour and bites a quarter-disc out of it, so the panel's
 * edge flows into the bar instead of ending at it.
 *
 * It is a local patch, not a screen-wide effect: it paints only its own
 * `size × size` box, inside whatever surface hosts it. Nothing about the
 * window model, exclusive zones or input regions has to change to use it.
 *
 *   corner: which side the solid mass hugs, i.e. where the two surfaces meet.
 *           InvertedCorner.TopLeft puts the mass top-left and curves away
 *           towards the bottom-right.
 */
Item {
    id: root

    enum Corner { TopLeft, TopRight, BottomLeft, BottomRight }

    property int corner: InvertedCorner.Corner.TopLeft
    property real size: 12
    property color color: "white"

    implicitWidth: size
    implicitHeight: size

    // One canonical shape (mass at top-left) mirrored into the other three, so
    // the arc geometry is written once and cannot drift between orientations.
    readonly property bool _mirrorX: corner === InvertedCorner.Corner.TopRight
                                  || corner === InvertedCorner.Corner.BottomRight
    readonly property bool _mirrorY: corner === InvertedCorner.Corner.BottomLeft
                                  || corner === InvertedCorner.Corner.BottomRight

    Shape {
        id: shape
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer   // analytic AA, no multisampling

        transform: Scale {
            origin.x: root.width / 2
            origin.y: root.height / 2
            xScale: root._mirrorX ? -1 : 1
            yScale: root._mirrorY ? -1 : 1
        }

        ShapePath {
            fillColor: root.color
            strokeWidth: 0
            strokeColor: "transparent"

            // Square hugging the top-left, with a quarter disc centred on the
            // opposite corner removed: the arc runs (size,0) -> (0,size).
            startX: 0
            startY: 0

            PathLine { x: root.size; y: 0 }
            PathArc {
                x: 0
                y: root.size
                radiusX: root.size
                radiusY: root.size
                direction: PathArc.Counterclockwise
            }
            PathLine { x: 0; y: 0 }
        }
    }
}
