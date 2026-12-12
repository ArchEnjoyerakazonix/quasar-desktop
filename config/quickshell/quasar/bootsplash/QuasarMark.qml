import QtQuick
import QtQuick.Shapes

/**
 * QuasarMark.qml — знак квазара, тот же самый.
 *
 * Геометрия слово в слово из assets/quasar.svg и из mark.py в
 * ~/Projects/quasar-boot-splash: холст 512, подъём 1.15 от центра, штрих 22,
 * цвет #8B5CF6. Знак с загрузочного экрана и знак здесь обязаны совпадать —
 * иначе на стыке plymouth и оболочки он дрогнет, а этот стык и есть всё, ради
 * чего занавес существует.
 *
 * Кольцо рисуется ломаной, а не дугой в сжатой системе координат: сжатие
 * вместе с фигурой сплющило бы и штрих, и он вышел бы разной толщины сверху и
 * с боков.
 */
Item {
    id: root

    readonly property real box: 512
    readonly property real lift: 1.15
    readonly property real stroke: 22
    readonly property color violet: "#8B5CF6"

    readonly property real ringRx: 205
    readonly property real ringRy: 52
    readonly property real ringTilt: -22 * Math.PI / 180
    readonly property real coreR: 128

    /// Сколько кольца прочерчено, 0…1.
    property real ringFraction: 1
    property real hexAlpha: 1
    property real hexScale: 1
    property real hexSpin: 0
    property real coreAlpha: 1
    property real coreScale: 1
    /// Положение искры на кольце в радианах; отрицательная непрозрачность прячет её.
    property real sparkAngle: 0
    property real sparkAlpha: 1

    implicitWidth: root.box * root.lift
    implicitHeight: root.box * root.lift

    /// Точка на кольце с учётом наклона — та же формула, что в mark.py.
    function ringPoint(angle: real): point {
        const x = root.ringRx * Math.cos(angle);
        const y = root.ringRy * Math.sin(angle);
        const c = Math.cos(root.ringTilt);
        const s = Math.sin(root.ringTilt);
        return Qt.point(256 + x * c - y * s, 256 + x * s + y * c);
    }

    function ringPolyline(fraction: real): var {
        const span = 2 * Math.PI * Math.min(1, fraction);
        const steps = Math.max(2, Math.round(240 * Math.min(1, fraction)));
        const pts = [];
        for (let i = 0; i <= steps; i++)
            pts.push(root.ringPoint(span * i / steps));
        return pts;
    }

    Item {
        anchors.centerIn: parent
        width: root.box
        height: root.box
        scale: root.lift

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            opacity: root.ringFraction > 0 ? 1 : 0

            ShapePath {
                strokeColor: root.violet
                strokeWidth: root.stroke
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                PathPolyline { path: root.ringPolyline(root.ringFraction) }
            }
        }

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            opacity: root.coreAlpha
            transform: Scale {
                origin.x: 256; origin.y: 256
                xScale: root.coreScale; yScale: root.coreScale
            }

            ShapePath {
                strokeColor: root.violet
                // Штрих не должен толстеть вместе с фигурой.
                strokeWidth: root.stroke / Math.max(0.01, root.coreScale)
                fillColor: "transparent"
                PathAngleArc {
                    centerX: 256; centerY: 256
                    radiusX: root.coreR; radiusY: root.coreR
                    startAngle: 0; sweepAngle: 360
                }
            }
        }

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            opacity: root.hexAlpha
            transform: [
                Rotation {
                    origin.x: 256; origin.y: 256
                    angle: root.hexSpin * 180 / Math.PI
                },
                Scale {
                    origin.x: 256; origin.y: 256
                    xScale: root.hexScale; yScale: root.hexScale
                }
            ]

            ShapePath {
                strokeColor: root.violet
                strokeWidth: root.stroke / Math.max(0.01, root.hexScale)
                fillColor: "transparent"
                joinStyle: ShapePath.RoundJoin
                PathPolyline {
                    path: [
                        Qt.point(256.0, 156.0), Qt.point(342.6, 206.0),
                        Qt.point(342.6, 306.0), Qt.point(256.0, 356.0),
                        Qt.point(169.4, 306.0), Qt.point(169.4, 206.0),
                        Qt.point(256.0, 156.0)
                    ]
                }
            }
        }

        // Искра. Мягкий ореол собран из трёх вложенных кругов, а не из
        // размытия: размытие на этом слое — лишний проход по всему экрану в
        // тот момент, когда машина ещё поднимается.
        Item {
            id: spark
            readonly property point at: root.ringPoint(root.sparkAngle)
            x: spark.at.x - width / 2
            y: spark.at.y - height / 2
            width: 92; height: 92
            opacity: Math.max(0, root.sparkAlpha)
            visible: opacity > 0.001

            Rectangle {
                anchors.centerIn: parent
                width: 92; height: 92; radius: 46
                color: root.violet; opacity: 0.16
            }
            Rectangle {
                anchors.centerIn: parent
                width: 46; height: 46; radius: 23
                color: root.violet; opacity: 0.4
            }
            Rectangle {
                anchors.centerIn: parent
                width: 20; height: 20; radius: 10
                color: "#EDE7FF"
            }
        }
    }
}
