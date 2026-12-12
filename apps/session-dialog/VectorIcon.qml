import QtQuick
import QtQuick.Shapes

Item {
    id: root

    property string name: "power"
    property color color: "#FFFFFF"
    property real strokeWidth: 2.0
    property real size: 22

    width: root.size
    height: root.size

    readonly property var iconPaths: {
        "power": "M 18.36 6.64 A 9 9 0 1 1 5.64 6.64 M 12 2 L 12 12",
        "restart": "M 21 12 A 9 9 0 1 1 12 3 A 9 9 0 0 1 20.36 7.64 M 21 3 L 21 8 L 16 8",
        "sleep": "M 21 12.79 A 9 9 0 1 1 11.21 3 A 7 7 0 0 0 21 12.79 Z",
        "lock": "M 5 11 L 19 11 L 19 21 L 5 21 Z M 7 11 L 7 7 A 5 5 0 0 1 17 7 L 17 11 M 12 15 L 12 17",
        "logout": "M 9 21 L 5 21 A 2 2 0 0 1 3 19 L 3 5 A 2 2 0 0 1 5 3 L 9 3 M 16 17 L 21 12 L 16 7 M 21 12 L 9 12",
        "hibernate": "M 19 21 L 5 21 M 12 17 L 12 3 M 6 11 L 12 17 L 18 11",
        "close": "M 18 6 L 6 18 M 6 6 L 18 18"
    }

    // Холст ровно 24×24 — в этих единицах и нарисованы все пути выше, и в них
    // же задаётся толщина штриха. Раньше холст равнялся итоговому размеру, а
    // пути с координатами до 24 в него не помещались; масштаб это скрывал, но
    // толщина штриха уезжала вместе с ним.
    Shape {
        width: 24
        height: 24
        anchors.centerIn: parent
        scale: root.size / 24.0

        // Кривые считаются аналитически, прямо на конечном разрешении.
        //
        // Здесь стоял layer.enabled с четырёхкратным сглаживанием. Он рисовал
        // иконку в текстуру размером с сам элемент — 34×34, — а на экран её
        // клали увеличенной в 1.42 раза, до 48 точек, да ещё и с подскоком на
        // 1.06 при наведении. Это растянутая картинка, отсюда и мыло, и
        // кривизна тонких линий.
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: root.color
            strokeWidth: root.strokeWidth
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg {
                path: root.iconPaths[root.name] || ""
            }
        }
    }
}
