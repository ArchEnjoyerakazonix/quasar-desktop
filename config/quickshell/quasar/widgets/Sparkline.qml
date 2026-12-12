pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import "../services"

/**
 * Sparkline.qml — a run of samples as one line, with the area under it filled.
 *
 * No axes and no grid: the point of a sparkline is the shape of the last
 * minute, and anything that has to be read defeats it. The newest sample is on
 * the right, which is the direction time has been running in every chart
 * anybody has ever seen.
 */
Item {
    id: root

    /// Values 0..1, oldest first.
    property var values: []
    property color stroke: AppearanceService.colPrimary
    property real thickness: 1.5
    /// How many samples the width represents, so a half-full history draws
    /// half a line rather than stretching to fill.
    property int capacity: 60

    implicitHeight: 34

    readonly property int count: root.values ? root.values.length : 0

    /// The newest sample sits at the right edge and older ones extend left,
    /// only as far as there is data. Growing from the left instead would put
    /// "now" in the middle of an empty chart for the first minute.
    function pointX(i) {
        const step = root.width / Math.max(1, root.capacity - 1);
        return root.width - (root.count - 1 - i) * step;
    }

    function pointY(v) {
        const inset = root.thickness;
        return inset + (root.height - inset * 2) * (1 - Math.max(0, Math.min(1, v)));
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        // The filled area first, so the line sits on top of its own shadow.
        ShapePath {
            strokeWidth: 0
            strokeColor: "transparent"
            fillGradient: LinearGradient {
                x1: 0; y1: 0
                x2: 0; y2: root.height
                GradientStop { position: 0.0; color: Qt.alpha(root.stroke, 0.28) }
                GradientStop { position: 1.0; color: Qt.alpha(root.stroke, 0.0) }
            }

            PathPolyline {
                path: {
                    const pts = [];
                    if (root.count < 2)
                        return pts;
                    pts.push(Qt.point(root.pointX(0), root.height));
                    for (let i = 0; i < root.count; i++)
                        pts.push(Qt.point(root.pointX(i), root.pointY(root.values[i])));
                    pts.push(Qt.point(root.pointX(root.count - 1), root.height));
                    return pts;
                }
            }
        }

        ShapePath {
            strokeWidth: root.thickness
            strokeColor: root.stroke
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin

            PathPolyline {
                path: {
                    const pts = [];
                    for (let i = 0; i < root.count; i++)
                        pts.push(Qt.point(root.pointX(i), root.pointY(root.values[i])));
                    return pts;
                }
            }
        }
    }

    /// A dot on the newest sample: it is the only value that is still true.
    Rectangle {
        visible: root.count > 1
        width: 5
        height: 5
        radius: 2.5
        color: root.stroke
        x: root.pointX(root.count - 1) - width / 2
        y: root.pointY(root.count > 0 ? root.values[root.count - 1] : 0) - height / 2
    }
}
