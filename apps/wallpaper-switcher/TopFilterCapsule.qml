import QtQuick
import QtQuick.Controls

/**
 * TopFilterCapsule.qml — строка отбора над каруселью обоев.
 *
 * Прошлая версия была снята с чужого макета один в один, вместе со смыслом,
 * которого за ней не стояло. Что было не так:
 *
 * 1. Один переключатель на две разные вещи. "all | recent | video" лежали в
 *    одной переменной, хотя video — это тип файла, а recent — порядок. Спросить
 *    "свежие видео" было нельзя: выбор одного сбрасывал другое.
 * 2. Две кнопки на одно действие. Чип "Recently applied" и часы рядом делали
 *    ровно одно и то же, причём по-разному: чип переключался туда-обратно, часы
 *    только включались.
 * 3. Чип обещал не то. "Recently applied" — это про историю применённого, а
 *    сортировка шла по дате файла. Теперь так и написано: "Newest".
 * 4. Девять точек палитры не значили ничего. Цвет обоям назначался как
 *    sha1(путь) % 9, то есть точка "красный" отдавала случайную девятую часть
 *    библиотеки. Теперь цвет берётся из самой картинки (см. scan.py), точка
 *    показывает, сколько за ней стоит, а пустая — не нажимается.
 * 5. Поиск раздвигал строку. Капсула меряется по содержимому, поэтому от
 *    щелчка по лупе вся она прыгала в сторону. Поле теперь на месте всегда.
 *
 * Добавлен счётчик: сколько показано из скольких. Без него отбор, ничего не
 * нашедший, выглядит как пустая библиотека.
 */
Item {
    id: capsule

    width: mainRow.width + 26
    height: 38

    /// "all" | "image" | "video" — что показывать.
    property string typeFilter: "all"
    /// Порядок. Ось, независимая от типа.
    property bool newestFirst: false
    /// Ключ корзины цвета ("red", "mono", ...) или "" — без отбора.
    property string activeColorFilter: ""
    property string searchQuery: ""

    /// {"red": 12, "blue": 28, ...} — сколько обоев стоит за каждой точкой
    /// при текущих прочих условиях.
    property var colorCounts: ({})
    property int shownCount: 0
    property int totalCount: 0
    property bool isLiquidGlass: false
    property bool isDarkScheme: true

    signal typeSelected(string kind)
    signal newestToggled(bool on)
    signal colorSelected(string key)
    signal searchChanged(string query)
    signal shuffleRequested()
    signal resetRequested()
    signal escapeRequested()

    readonly property bool anyFilter: capsule.typeFilter !== "all"
                                   || capsule.newestFirst
                                   || capsule.activeColorFilter !== ""
                                   || capsule.searchQuery.length > 0

    // Порядок корзин — по кругу тона, как в спектре, а не по вкусу. Последняя
    // — для всего, у чего тона нет; она и выглядит нейтрально.
    readonly property var colorKeys: ["red", "orange", "yellow", "green",
                                      "cyan", "blue", "purple", "pink", "mono"]
    readonly property var colorHex: ({
        "red": "#f2492f", "orange": "#ff8a00", "yellow": "#ffd23f",
        "green": "#35c46b", "cyan": "#22b8cf", "blue": "#2f7ef2",
        "purple": "#8b5cf6", "pink": "#ff3d8b", "mono": "#b8bdc9"
    })

    function countFor(key) {
        const n = capsule.colorCounts ? capsule.colorCounts[key] : 0;
        return n ? n : 0;
    }

    function focusSearch() {
        searchInput.forceActiveFocus();
    }

    /// Пока набирают в поле, горячие клавиши оболочки молчат: иначе "n" из
    /// имени файла переключала бы сортировку.
    readonly property bool searchFocused: searchInput.activeFocus

    // ── палитра строки ───────────────────────────────────────────────────
    readonly property color tone0: capsule.isLiquidGlass && !capsule.isDarkScheme ? "#0D1520" : "#ffffff"
    readonly property color tone1: capsule.isLiquidGlass
        ? (capsule.isDarkScheme ? "#CBD5E1" : "#334155") : "#8b90a2"
    readonly property color tone2: capsule.isLiquidGlass
        ? (capsule.isDarkScheme ? "#94A3B8" : "#64748B") : "#5d6274"
    readonly property color fillOn: capsule.isLiquidGlass
        ? Qt.rgba(1, 1, 1, capsule.isDarkScheme ? 0.20 : 0.72) : "#282a38"
    readonly property color fillHover: capsule.isLiquidGlass
        ? Qt.rgba(1, 1, 1, capsule.isDarkScheme ? 0.12 : 0.50) : "#1e202b"

    Rectangle {
        anchors.fill: parent
        radius: parent.height / 2
        color: capsule.isLiquidGlass
            ? (capsule.isDarkScheme ? Qt.rgba(0.06, 0.09, 0.13, 0.38) : Qt.rgba(0.96, 0.97, 1.0, 0.56))
            : Qt.rgba(0.07, 0.08, 0.11, 0.95)
        border.color: capsule.isLiquidGlass
            ? (capsule.isDarkScheme ? Qt.rgba(1, 1, 1, 0.34) : Qt.rgba(1, 1, 1, 0.85))
            : Qt.rgba(1, 1, 1, 0.08)
        border.width: 1
        clip: true

        // Top specular optical sheen
        Rectangle {
            visible: capsule.isLiquidGlass
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: Math.round(parent.height * 0.48)
            radius: parent.radius
            bottomLeftRadius: 0
            bottomRightRadius: 0
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, capsule.isDarkScheme ? 0.18 : 0.38) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }
    }

    // ── рисованные значки ────────────────────────────────────────────────
    //
    // Раньше тут соседствовали нарисованные фигуры и эмодзи (▶, 🔍, ✕).
    // Эмодзи берутся из шрифта эмодзи: другой вес, другой размер, свой цвет —
    // рядом с линиями в один пиксель это видно сразу. Теперь всё рисуется.
    component Glyph: Canvas {
        id: g
        property string kind: "grid"
        property color stroke: "#8b90a2"
        width: 14
        height: 14
        onStrokeChanged: requestPaint()
        onKindChanged: requestPaint()
        onPaint: {
            const c = getContext("2d");
            c.reset();
            c.strokeStyle = g.stroke;
            c.fillStyle = g.stroke;
            c.lineWidth = 1.3;
            c.lineCap = "round";
            c.lineJoin = "round";
            if (g.kind === "grid") {
                const s = 5.4, gap = 1.4, o = (14 - (s * 2 + gap)) / 2;
                for (let i = 0; i < 2; ++i)
                    for (let j = 0; j < 2; ++j)
                        c.fillRect(o + i * (s + gap), o + j * (s + gap), s, s);
            } else if (g.kind === "image") {
                c.strokeRect(1.6, 2.6, 10.8, 8.8);
                c.beginPath();
                c.arc(4.6, 5.6, 1.15, 0, Math.PI * 2);
                c.fill();
                c.beginPath();
                c.moveTo(2.4, 10.4);
                c.lineTo(5.8, 7.2);
                c.lineTo(8.0, 9.2);
                c.lineTo(9.6, 7.8);
                c.lineTo(11.6, 9.8);
                c.stroke();
            } else if (g.kind === "play") {
                c.beginPath();
                c.moveTo(4.4, 2.6);
                c.lineTo(11.2, 7.0);
                c.lineTo(4.4, 11.4);
                c.closePath();
                c.fill();
            } else if (g.kind === "clock") {
                c.beginPath();
                c.arc(7, 7, 5.3, 0, Math.PI * 2);
                c.stroke();
                c.beginPath();
                c.moveTo(7, 3.6);
                c.lineTo(7, 7.2);
                c.lineTo(9.6, 8.6);
                c.stroke();
            } else if (g.kind === "search") {
                c.beginPath();
                c.arc(6.1, 6.1, 3.9, 0, Math.PI * 2);
                c.stroke();
                c.beginPath();
                c.moveTo(9.1, 9.1);
                c.lineTo(12.2, 12.2);
                c.stroke();
            } else if (g.kind === "cross") {
                c.beginPath();
                c.moveTo(3.4, 3.4); c.lineTo(10.6, 10.6);
                c.moveTo(10.6, 3.4); c.lineTo(3.4, 10.6);
                c.stroke();
            }
        }
    }

    // ── кнопка-значок ────────────────────────────────────────────────────
    component IconButton: Rectangle {
        id: ib
        property string kind: "grid"
        property bool on: false
        property bool enabledHint: true
        property string hint: ""
        signal activated()

        width: 26
        height: 26
        radius: 7
        color: ib.on ? capsule.fillOn : (ibMouse.containsMouse ? capsule.fillHover : "transparent")
        border.color: ib.on ? Qt.rgba(1, 1, 1, 0.16) : "transparent"
        border.width: 1
        Behavior on color { ColorAnimation { duration: 110 } }

        Glyph {
            anchors.centerIn: parent
            kind: ib.kind
            stroke: ib.on ? capsule.tone0
                          : (ibMouse.containsMouse ? capsule.tone0 : capsule.tone1)
        }

        MouseArea {
            id: ibMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: ib.activated()
        }

        ToolTip.visible: ib.hint !== "" && ibMouse.containsMouse
        ToolTip.text: ib.hint
        ToolTip.delay: 450
    }

    Row {
        id: mainRow
        anchors.centerIn: parent
        spacing: 9

        // ── 1. Тип: ровно одно из трёх ───────────────────────────────────
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: typeRow.width + 6
            height: 30
            radius: 15
            color: Qt.rgba(1, 1, 1, 0.035)

            Row {
                id: typeRow
                anchors.centerIn: parent
                spacing: 2

                IconButton {
                    kind: "grid"
                    hint: qsTr("Everything")
                    on: capsule.typeFilter === "all"
                    onActivated: capsule.typeSelected("all")
                }
                IconButton {
                    kind: "image"
                    hint: qsTr("Stills only")
                    on: capsule.typeFilter === "image"
                    onActivated: capsule.typeSelected("image")
                }
                IconButton {
                    kind: "play"
                    hint: qsTr("Live only")
                    on: capsule.typeFilter === "video"
                    onActivated: capsule.typeSelected("video")
                }
            }
        }

        // ── 2. Порядок: своя ось, а не четвёртый тип ─────────────────────
        Rectangle {
            id: newestChip
            anchors.verticalCenter: parent.verticalCenter
            height: 26
            width: newestRow.width + 18
            radius: 13
            color: capsule.newestFirst ? capsule.fillOn
                 : (newestMouse.containsMouse ? capsule.fillHover : "transparent")
            border.color: capsule.newestFirst ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.07)
            border.width: 1
            Behavior on color { ColorAnimation { duration: 110 } }

            Row {
                id: newestRow
                anchors.centerIn: parent
                spacing: 6

                Glyph {
                    anchors.verticalCenter: parent.verticalCenter
                    kind: "clock"
                    stroke: capsule.newestFirst ? capsule.tone0 : capsule.tone1
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    // Честное имя действия. Чип назывался "Recently applied",
                    // а сортировка шла по дате файла — это разные вещи, и
                    // истории применённого здесь нет.
                    text: qsTr("Newest")
                    font.family: "JetBrains Mono, monospace"
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    color: capsule.newestFirst ? capsule.tone0 : capsule.tone1
                }
            }

            MouseArea {
                id: newestMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: capsule.newestToggled(!capsule.newestFirst)
            }

            ToolTip.visible: newestMouse.containsMouse
            ToolTip.text: qsTr("Sort by file date, newest first")
            ToolTip.delay: 450
        }

        Rectangle {
            width: 1
            height: 15
            anchors.verticalCenter: parent.verticalCenter
            color: Qt.rgba(1, 1, 1, 0.10)
        }

        // ── 3. Цвет ──────────────────────────────────────────────────────
        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 7

            Repeater {
                model: capsule.colorKeys

                delegate: Item {
                    id: swatch
                    required property string modelData

                    readonly property int count: capsule.countFor(swatch.modelData)
                    readonly property bool live: swatch.count > 0
                    readonly property bool isOn: capsule.activeColorFilter === swatch.modelData

                    width: 16
                    height: 16
                    anchors.verticalCenter: parent.verticalCenter

                    Rectangle {
                        anchors.centerIn: parent
                        width: swatch.isOn ? 16 : (swatchMouse.containsMouse && swatch.live ? 15 : 12)
                        height: width
                        radius: width / 2
                        color: capsule.colorHex[swatch.modelData]
                        // Пустая корзина не притворяется доступной. Раньше все
                        // девять выглядели одинаково, и половина из них просто
                        // опустошала экран.
                        opacity: swatch.live ? 1.0 : 0.22
                        border.color: "#ffffff"
                        border.width: swatch.isOn ? 2 : 0
                        Behavior on width { NumberAnimation { duration: 110 } }
                        Behavior on opacity { NumberAnimation { duration: 110 } }
                    }

                    MouseArea {
                        id: swatchMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: swatch.live
                        cursorShape: Qt.PointingHandCursor
                        onClicked: capsule.colorSelected(swatch.isOn ? "" : swatch.modelData)
                    }

                    ToolTip.visible: swatchMouse.containsMouse
                    ToolTip.text: swatch.live ? swatch.modelData + " · " + swatch.count
                                              : swatch.modelData + " · " + qsTr("none")
                    ToolTip.delay: 350
                }
            }
        }

        Rectangle {
            width: 1
            height: 15
            anchors.verticalCenter: parent.verticalCenter
            color: Qt.rgba(1, 1, 1, 0.10)
        }

        // ── 4. Поиск: на месте всегда ────────────────────────────────────
        Rectangle {
            id: searchBox
            anchors.verticalCenter: parent.verticalCenter
            height: 26
            width: 152
            radius: 13
            color: capsule.isLiquidGlass
                 ? Qt.rgba(1, 1, 1, searchInput.activeFocus ? 0.16 : 0.10)
                 : (searchInput.activeFocus ? "#181a24"
                    : (searchMouse.containsMouse ? capsule.fillHover : Qt.rgba(1, 1, 1, 0.035)))
            border.color: capsule.isLiquidGlass
                 ? (searchInput.activeFocus ? "#64D2FF" : Qt.rgba(1, 1, 1, 0.24))
                 : (searchInput.activeFocus ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(1, 1, 1, 0.07))
            border.width: 1
            Behavior on color { ColorAnimation { duration: 110 } }

            MouseArea {
                id: searchMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.IBeamCursor
                onClicked: searchInput.forceActiveFocus()
            }

            Glyph {
                id: searchGlyph
                anchors.left: parent.left
                anchors.leftMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                kind: "search"
                stroke: searchInput.activeFocus || capsule.searchQuery.length > 0
                        ? capsule.tone0 : capsule.tone1
            }

            TextInput {
                id: searchInput
                anchors.left: searchGlyph.right
                anchors.leftMargin: 7
                anchors.right: searchClear.visible ? searchClear.left : parent.right
                anchors.rightMargin: 7
                anchors.verticalCenter: parent.verticalCenter
                color: "#ffffff"
                font.pixelSize: 11
                font.family: "JetBrains Mono, monospace"
                selectByMouse: true
                clip: true

                Text {
                    anchors.fill: parent
                    verticalAlignment: Text.AlignVCenter
                    text: qsTr("name…")
                    color: capsule.tone2
                    font: parent.font
                    visible: !parent.text
                }

                onTextChanged: {
                    capsule.searchQuery = text;
                    capsule.searchChanged(text);
                }

                Keys.onEscapePressed: {
                    capsule.escapeRequested();
                }
            }

            Glyph {
                id: searchClear
                anchors.right: parent.right
                anchors.rightMargin: 7
                anchors.verticalCenter: parent.verticalCenter
                width: 12
                height: 12
                kind: "cross"
                visible: searchInput.text.length > 0
                stroke: clearMouse.containsMouse ? capsule.tone0 : capsule.tone1

                MouseArea {
                    id: clearMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: searchInput.text = ""
                }
            }
        }

        // ── 5. Сколько нашлось ───────────────────────────────────────────
        //
        // Отбор, не нашедший ничего, без этого выглядит как пустая библиотека.
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: capsule.anyFilter ? (capsule.shownCount + "/" + capsule.totalCount)
                                    : capsule.totalCount
            font.family: "JetBrains Mono, monospace"
            font.pixelSize: 11
            color: capsule.anyFilter && capsule.shownCount === 0 ? "#f2492f"
                 : (capsule.anyFilter ? capsule.tone0 : capsule.tone2)
        }

        // ── 6. Сбросить всё ──────────────────────────────────────────────
        IconButton {
            anchors.verticalCenter: parent.verticalCenter
            kind: "cross"
            hint: qsTr("Clear filters")
            visible: capsule.anyFilter
            onActivated: capsule.resetRequested()
        }
    }
}
