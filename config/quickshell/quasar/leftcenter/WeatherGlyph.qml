pragma ComponentBehavior: Bound

import QtQuick

/**
 * WeatherGlyph.qml — погодный значок, нарисованный, а не шрифтовой.
 *
 * На образце значки плотные и белые. У шрифта Material Symbols за это отвечает
 * переменная ось FILL, но здесь она не действует: семейство разрешается в
 * статическое начертание, и облако остаётся тонкой обводкой — рядом с крупными
 * цифрами это выглядит случайным. Пробовал и через renderType: не помогает.
 *
 * Поэтому фигуры рисуются руками. Заодно снимается и разнобой: у шрифта солнце,
 * облако и капли нарисованы в разной манере и с разной плотностью, а здесь они
 * одного языка — сплошная заливка, скруглённые концы, один масштаб.
 *
 * Холст всегда 100×100 и масштабируется под размер: все координаты ниже — в
 * этих ста единицах, и читать их можно как проценты.
 */
Canvas {
    id: root

    /// clear | cloudy | partly | fog | rain | snow | storm
    property string kind: "cloudy"
    /// Ночью солнце меняется на месяц, а «ясно» — на чистый месяц.
    property bool night: false
    property color tint: "#ffffff"
    property real size: 32

    width: root.size
    height: root.size
    antialiasing: true

    onKindChanged: requestPaint()
    onNightChanged: requestPaint()
    onTintChanged: requestPaint()
    onSizeChanged: requestPaint()

    // ── фигуры ───────────────────────────────────────────────────────────

    /// Облако из трёх долей: левая и правая пониже, средняя главная сверху.
    /// Дуги идут подряд одним контуром, поэтому между ними нет швов.
    ///
    /// Канонический размер — x 10..94, y 18..80, то есть облако занимает почти
    /// весь холст. Сперва оно было вдвое мельче и висело в пустоте: на значке в
    /// тридцать точек от фигуры оставалось меньше десяти, и получалось пятно
    /// вместо облака.
    function cloud(c) {
        c.beginPath();
        c.arc(30, 60, 20, Math.PI * 0.5, Math.PI * 1.5);
        c.arc(52, 44, 26, Math.PI * 1.0, Math.PI * 2.0);
        c.arc(74, 60, 20, Math.PI * 1.5, Math.PI * 0.5);
        c.closePath();
        c.fill();
    }

    /// То же облако, уменьшенное и сдвинутое — чтобы из-за него выглядывало
    /// светило.
    function cloudAt(c, dx, dy, s) {
        c.save();
        c.translate(dx, dy);
        c.scale(s, s);
        root.cloud(c);
        c.restore();
    }

    function sun(c, cx, cy, r, rays) {
        c.beginPath();
        c.arc(cx, cy, r, 0, Math.PI * 2);
        c.fill();
        if (!rays) return;
        c.lineWidth = r * 0.36;
        c.lineCap = "round";
        for (let i = 0; i < 8; ++i) {
            const a = i * Math.PI / 4;
            c.beginPath();
            c.moveTo(cx + Math.cos(a) * r * 1.5, cy + Math.sin(a) * r * 1.5);
            c.lineTo(cx + Math.cos(a) * r * 2.05, cy + Math.sin(a) * r * 2.05);
            c.stroke();
        }
    }

    /// Месяц: дуга снаружи и встречная дуга внутри, замкнутые в один контур.
    function moon(c, cx, cy, r) {
        c.beginPath();
        c.arc(cx, cy, r, Math.PI * 0.30, Math.PI * 1.40);
        c.arc(cx + r * 0.52, cy - r * 0.38, r * 0.94, Math.PI * 1.32, Math.PI * 0.40, true);
        c.closePath();
        c.fill();
    }

    /// Косые штрихи дождя под облаком.
    function rain(c, y) {
        c.lineWidth = 8;
        c.lineCap = "round";
        for (let i = 0; i < 3; ++i) {
            const x = 28 + i * 22;
            c.beginPath();
            c.moveTo(x + 6, y);
            c.lineTo(x - 4, y + 20);
            c.stroke();
        }
    }

    function snow(c, y) {
        for (let i = 0; i < 3; ++i) {
            c.beginPath();
            c.arc(28 + i * 22, y + 9, 6, 0, Math.PI * 2);
            c.fill();
        }
    }

    onPaint: {
        const c = getContext("2d");
        c.reset();
        c.scale(root.width / 100, root.height / 100);
        c.fillStyle = root.tint;
        c.strokeStyle = root.tint;

        switch (root.kind) {
        case "clear":
            if (root.night) root.moon(c, 52, 50, 34);
            else root.sun(c, 50, 50, 22, true);
            break;

        case "partly":
            // Светило выглядывает из-за облака сверху справа, как на образце:
            // облако сдвинуто вниз-влево и уменьшено, чтобы не съесть его.
            if (root.night) root.moon(c, 74, 30, 25);
            else root.sun(c, 72, 28, 17, true);
            root.cloudAt(c, 2, 26, 0.86);
            break;

        case "cloudy":
            root.cloud(c);
            break;

        case "fog":
            root.cloudAt(c, 4, -8, 0.84);
            c.lineWidth = 9;
            c.lineCap = "round";
            for (let i = 0; i < 2; ++i) {
                c.beginPath();
                c.moveTo(22 + i * 8, 76 + i * 16);
                c.lineTo(82 - i * 8, 76 + i * 16);
                c.stroke();
            }
            break;

        case "rain":
            root.cloudAt(c, 4, -10, 0.84);
            root.rain(c, 70);
            break;

        case "snow":
            root.cloudAt(c, 4, -10, 0.84);
            root.snow(c, 70);
            break;

        case "storm":
            root.cloudAt(c, 4, -14, 0.84);
            c.beginPath();
            c.moveTo(58, 60);
            c.lineTo(38, 84);
            c.lineTo(51, 84);
            c.lineTo(43, 102);
            c.lineTo(66, 74);
            c.lineTo(52, 74);
            c.closePath();
            c.fill();
            break;
        }
    }
}
