pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import QtQuick.Shapes
import Quickshell.Wayland
import "../services"

/**
 * BootCurtain.qml — последний отрезок загрузочной анимации.
 *
 * Между уходом plymouth и появлением обоев экран пустует несколько секунд:
 * SDDM забирает VT, поднимается Hyprland, оболочка рисует бар, и только потом
 * приходят обои. Раньше это была просто чернота. Занавес закрывает её тем же
 * знаком, на котором plymouth остановился, и растворяется, когда обои
 * действительно на экране.
 *
 * Сценарий повторяет ~/Projects/quasar-boot-splash/timeline.py: там же
 * нарезаются кадры для plymouth. Числа продублированы, и это осознанно — тащить
 * сюда питонов модуль неоткуда, — но расходиться им нельзя.
 *
 * Показывается один раз за загрузку. Оболочка перезапускается и сама по себе
 * (её поднимает сторож), и руками при правке — занавес на каждый такой
 * перезапуск был бы не украшением, а помехой.
 */
Scope {
    id: root

    // ---- сценарий, зеркало timeline.py ----
    readonly property real ringStart: 0.10
    readonly property real ringEnd: 1.15
    readonly property real hexStart: 0.95
    readonly property real hexEnd: 1.50
    readonly property real coreStart: 1.30
    readonly property real coreEnd: 1.85
    readonly property real assembled: 1.85
    readonly property real orbitPeriod: 3.4
    readonly property real breathPeriod: 2.8

    /// Дольше этого занавес не держится ни при каких условиях: не появились
    /// обои — не повод запереть рабочий стол.
    readonly property int holdCapMs: 9000
    /// И не короче этого. Обои теперь играются с локальной копии и поспевают
    /// раньше оболочки, так что занавес успевал растворяться в тот же кадр, в
    /// котором появился — на экране это читалось как моргание, а не как
    /// переход.
    readonly property int minHoldMs: 700
    /// Оболочка старше этого возраста системы считается перезапущенной, а не
    /// поднятой при входе.
    readonly property real freshBootSeconds: 150

    property bool active: false
    property bool leaving: false
    property real t: 0

    function show(): void {
        root.leaving = false;
        root.t = root.assembled;
        root.active = true;
        clock.restart();
        minHold.elapsedOnce = false;
        minHold.pending = false;
        minHold.restart();
        capTimer.restart();
        wallpaperTimer.restart();
    }

    function dismiss(): void {
        if (!root.active || root.leaving)
            return;
        if (!minHold.running && minHold.interval > 0 && !minHold.elapsedOnce) {
            minHold.pending = true;
            return;
        }
        root.leaving = true;
        capTimer.stop();
        wallpaperTimer.stop();
    }

    function _span(a: real, b: real): real {
        if (b <= a)
            return root.t >= b ? 1 : 0;
        return Math.max(0, Math.min(1, (root.t - a) / (b - a)));
    }

    function _easeOutCubic(x: real): real {
        return 1 - Math.pow(1 - x, 3);
    }

    function _easeOutBack(x: real): real {
        const c = 1.9;
        return 1 + (c + 1) * Math.pow(x - 1, 3) + c * Math.pow(x - 1, 2);
    }

    readonly property real breath: root.t < root.assembled ? 1
        : 0.72 + 0.28 * (Math.cos((root.t - root.assembled) / root.breathPeriod * 2 * Math.PI) + 1) / 2

    // Время сценария. Анимация вместо таймера: кадры считает сам Qt, а не мы
    // поверх него, и рывков при загруженной машине меньше.
    // Отсчёт начинается с собранного знака, а не с нуля.
    //
    // К моменту, когда поднимается оболочка, plymouth уже несколько секунд
    // показывает собранный знак. Занавес, начинавший сборку заново, давал на
    // экране перемотку: знак разбирался и собирался второй раз подряд. Здесь
    // мы подхватываем то, на чём plymouth остановился, и просто продолжаем
    // вращение.
    //
    // Значение задаётся именно в `from`: присваивание root.t перед restart()
    // ничего не даёт — анимация перебивает его своим первым кадром.
    NumberAnimation {
        id: clock
        target: root
        property: "t"
        from: root.assembled
        to: root.assembled + 600
        duration: 600000
        running: false
    }

    // Выдержка перед уходом. Если обои нашлись раньше, занавес дожидается её и
    // только потом растворяется.
    Timer {
        id: minHold
        interval: root.minHoldMs
        property bool elapsedOnce: false
        property bool pending: false
        onTriggered: {
            minHold.elapsedOnce = true;
            if (minHold.pending) {
                minHold.pending = false;
                root.dismiss();
            }
        }
    }

    Timer {
        id: capTimer
        interval: root.holdCapMs
        onTriggered: root.dismiss()
    }

    // Обои появились — занавес больше не нужен. Смотрим на слой на экране, а
    // не на живой процесс: проигрыватель может быть запущен и ничего не
    // рисовать, так уже было.
    Timer {
        id: wallpaperTimer
        interval: 400
        repeat: true
        onTriggered: {
            if (root.t < root.assembled || layersProc.running)
                return;
            layersProc.running = true;
        }
    }

    Process {
        id: layersProc
        command: ["hyprctl", "layers", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                let data;
                try {
                    data = JSON.parse(this.text);
                } catch (e) {
                    return;                       // не разобрали — ждём дальше
                }
                const painters = ["mpvpaper", "hyprpaper", "swww-daemon", "awww-daemon"];
                for (const screen of Object.values(data ?? {})) {
                    for (const level of Object.values(screen?.levels ?? {})) {
                        for (const layer of level) {
                            if (painters.indexOf(layer?.namespace ?? "") >= 0) {
                                root.dismiss();
                                return;
                            }
                        }
                    }
                }
            }
        }
    }

    FileView {
        id: uptimeFile
        path: "/proc/uptime"
        preload: true
    }

    Component.onCompleted: {
        const raw = String(uptimeFile.text() ?? "");
        const seconds = parseFloat(raw.split(" ")[0]);
        if (isFinite(seconds) && seconds < root.freshBootSeconds)
            root.show();
    }

    Variants {
        model: Quickshell.screens

        delegate: PanelWindow {
            id: panel
            required property var modelData
            screen: panel.modelData

            visible: root.active
            color: "transparent"

            WlrLayershell.namespace: "quickshell:bootcurtain"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore

            anchors { top: true; bottom: true; left: true; right: true }

            // Занавес ничего не принимает: под ним уже живой рабочий стол, и
            // щелчок, съеденный картинкой, был бы потерян.
            mask: Region {}

            Rectangle {
                id: sheet
                anchors.fill: parent
                opacity: root.leaving ? 0 : 1
                scale: root.leaving ? 1.05 : 1

                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#0B0A14" }
                    GradientStop { position: 1.0; color: "#06050C" }
                }

                Behavior on opacity {
                    NumberAnimation {
                        duration: 700
                        easing.type: Easing.InOutQuad
                        onRunningChanged: {
                            if (!running && root.leaving)
                                root.active = false;
                        }
                    }
                }
                Behavior on scale {
                    NumberAnimation { duration: 700; easing.type: Easing.OutCubic }
                }

                // Свечение под знаком.
                //
                // Сперва здесь были три вложенных круга с малой прозрачностью —
                // дешёвая замена размытию. На экране они читались тремя
                // отчётливыми кольцами: у каждого круга свой край, и края
                // видны. Настоящий радиальный градиент стоит столько же и не
                // ступенчатый.
                Shape {
                    anchors.centerIn: parent
                    width: 1400; height: 1400
                    preferredRendererType: Shape.CurveRenderer
                    opacity: Math.min(1, root.t / 0.30) * (0.75 + 0.25 * root.breath)

                    ShapePath {
                        strokeWidth: -1
                        fillGradient: RadialGradient {
                            centerX: 700; centerY: 700; centerRadius: 700
                            focalX: 700; focalY: 700; focalRadius: 0
                            GradientStop { position: 0.00; color: "#338B5CF6" }
                            GradientStop { position: 0.25; color: "#1E8B5CF6" }
                            GradientStop { position: 0.55; color: "#0F8B5CF6" }
                            GradientStop { position: 0.80; color: "#058B5CF6" }
                            GradientStop { position: 1.00; color: "#008B5CF6" }
                        }
                        PathAngleArc {
                            centerX: 700; centerY: 700
                            radiusX: 700; radiusY: 700
                            startAngle: 0; sweepAngle: 360
                        }
                    }
                }

                QuasarMark {
                    anchors.centerIn: parent
                    scale: 1.22

                    ringFraction: root._easeOutCubic(root._span(root.ringStart, root.ringEnd))
                    hexAlpha: root._span(root.hexStart, root.hexEnd)
                    hexScale: 0.80 + 0.20 * root._easeOutBack(root._span(root.hexStart, root.hexEnd))
                    hexSpin: -14 * Math.PI / 180 * (1 - root._easeOutCubic(root._span(root.hexStart, root.hexEnd)))
                    coreAlpha: root._span(root.coreStart, root.coreEnd) * root.breath
                    coreScale: 0.86 + 0.14 * root._easeOutBack(root._span(root.coreStart, root.coreEnd))

                    sparkAlpha: root.t > root.ringStart ? 1 : 0
                    sparkAngle: root.t < root.ringEnd
                        ? root._easeOutCubic(root._span(root.ringStart, root.ringEnd)) * 2 * Math.PI
                        : (root.t - root.ringEnd) / root.orbitPeriod * 2 * Math.PI
                }
            }
        }
    }
}
