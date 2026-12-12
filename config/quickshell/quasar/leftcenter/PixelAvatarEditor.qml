pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs as Dialogs
import QtQuick.Layouts
import "../services"
import "../widgets"

Rectangle {
    id: editor

    readonly property int gridSize: 24
    readonly property var colors: ["#191627", "#482760", "#8251A5", "#C992EA",
                                  "#FFE2BC", "#FFF4F7", "#FFC680", "#69D2BD"]
    property var pixels: emptyGrid()
    property var undoStack: []
    property color ink: "#C992EA"
    property bool erase: false
    property bool saving: false
    property int cursorX: 0
    property int cursorY: 0
    readonly property bool hasDrawing: pixels.some(pixel => pixel !== "")
    signal saveRequested(string name, var pixels)

    implicitHeight: controls.implicitHeight + 24
    radius: 14
    color: Qt.alpha(AppearanceService.colOnSurface, 0.055)

    function emptyGrid(): var {
        return new Array(gridSize * gridSize).fill("");
    }

    function remember(): void {
        editor.undoStack = editor.undoStack.slice(-29).concat([editor.pixels]);
    }

    function undo(): void {
        if (editor.undoStack.length === 0)
            return;
        editor.pixels = editor.undoStack[editor.undoStack.length - 1];
        editor.undoStack = editor.undoStack.slice(0, -1);
    }

    function clearDrawing(): void {
        if (editor.hasDrawing) {
            editor.remember();
            editor.pixels = editor.emptyGrid();
        }
    }

    function loadDrawing(drawing: var): void {
        editor.remember();
        editor.pixels = drawing.pixels.slice();
        nameInput.text = drawing.name;
    }

    function pixelColor(): string {
        if (editor.erase)
            return "";
        const channels = [editor.ink.r, editor.ink.g, editor.ink.b];
        return "#" + channels.map(channel => Math.round(channel * 255).toString(16).padStart(2, "0")).join("");
    }

    function paintStroke(x0: int, y0: int, x1: int, y1: int): void {
        const next = editor.pixels.slice();
        const color = editor.pixelColor();
        const dx = Math.abs(x1 - x0);
        const dy = -Math.abs(y1 - y0);
        const stepX = x0 < x1 ? 1 : -1;
        const stepY = y0 < y1 ? 1 : -1;
        let error = dx + dy;
        while (true) {
            next[y0 * editor.gridSize + x0] = color;
            if (x0 === x1 && y0 === y1)
                break;
            const twice = 2 * error;
            if (twice >= dy) { error += dy; x0 += stepX; }
            if (twice <= dx) { error += dx; y0 += stepY; }
        }
        editor.pixels = next;
    }

    onPixelsChanged: canvas.requestPaint()
    onCursorXChanged: canvas.requestPaint()
    onCursorYChanged: canvas.requestPaint()

    Dialogs.ColorDialog {
        id: colorDialog
        onAccepted: {
            editor.ink = selectedColor;
            editor.erase = false;
        }
    }

    component EditorButton: Button {
        id: button
        font.family: AppearanceService.fontFamily
        font.pixelSize: 11
        padding: 5
        contentItem: Text {
            text: button.text
            font: button.font
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            color: button.enabled ? AppearanceService.colOnSurface : AppearanceService.colOnSurfaceVariant
        }
        background: Rectangle {
            implicitHeight: 30
            radius: 8
            color: Qt.alpha(button.highlighted ? AppearanceService.colPrimary : AppearanceService.colOnSurface,
                            button.hovered || button.highlighted ? 0.19 : 0.08)
            border.width: button.visualFocus ? 2 : 0
            border.color: AppearanceService.colPrimary
        }
    }

    ColumnLayout {
        id: controls
        anchors.fill: parent
        anchors.margins: 12
        spacing: 9

        Text {
            text: LocaleService.t("chibi.pixel_builder_title", "Pixel builder  ·  24 × 24")
            color: AppearanceService.colOnSurface
            font.family: AppearanceService.fontFamily
            font.weight: Font.DemiBold
            font.pixelSize: 13
        }

        Canvas {
            id: canvas
            objectName: "chibi-pixel-canvas"
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: Math.min(288, Math.floor((editor.width - 24) / editor.gridSize) * editor.gridSize)
            Layout.preferredHeight: width
            readonly property real cell: width / editor.gridSize
            activeFocusOnTab: true
            Accessible.name: LocaleService.t("chibi.drawing_grid_a11y", "24 by 24 drawing grid")
            Accessible.description: LocaleService.t("chibi.drawing_grid_desc", "Use the arrow keys to move and Space to draw or erase")
            onActiveFocusChanged: requestPaint()
            onWidthChanged: requestPaint()
            onPaint: {
                const context = getContext("2d");
                context.reset();
                context.fillStyle = "#171722";
                context.fillRect(0, 0, width, height);
                for (let y = 0; y < editor.gridSize; y++) {
                    for (let x = 0; x < editor.gridSize; x++) {
                        const pixel = editor.pixels[y * editor.gridSize + x];
                        if (pixel) {
                            context.fillStyle = pixel;
                            context.fillRect(x * cell, y * cell, cell, cell);
                        } else if ((Math.floor(x / 2) + Math.floor(y / 2)) % 2 === 0) {
                            context.fillStyle = "#242433";
                            context.fillRect(x * cell, y * cell, cell, cell);
                        }
                    }
                }
                context.strokeStyle = "rgba(235,225,248,0.12)";
                context.lineWidth = 1;
                context.beginPath();
                for (let i = 1; i < editor.gridSize; i++) {
                    const v = i * cell + 0.5;
                    context.moveTo(v, 0); context.lineTo(v, height);
                    context.moveTo(0, v); context.lineTo(width, v);
                }
                context.stroke();
                if (activeFocus) {
                    context.strokeStyle = "#FFFFFF";
                    context.strokeRect(editor.cursorX * cell + 1, editor.cursorY * cell + 1, cell - 2, cell - 2);
                }
            }

            Keys.onPressed: event => {
                if (editor.saving)
                    return;
                if (event.key === Qt.Key_Left)
                    editor.cursorX = Math.max(0, editor.cursorX - 1);
                else if (event.key === Qt.Key_Right)
                    editor.cursorX = Math.min(editor.gridSize - 1, editor.cursorX + 1);
                else if (event.key === Qt.Key_Up)
                    editor.cursorY = Math.max(0, editor.cursorY - 1);
                else if (event.key === Qt.Key_Down)
                    editor.cursorY = Math.min(editor.gridSize - 1, editor.cursorY + 1);
                else if (event.key === Qt.Key_Space) {
                    editor.remember();
                    editor.paintStroke(editor.cursorX, editor.cursorY, editor.cursorX, editor.cursorY);
                } else {
                    return;
                }
                event.accepted = true;
            }

            MouseArea {
                anchors.fill: parent
                preventStealing: true
                enabled: !editor.saving
                cursorShape: Qt.CrossCursor
                function cellAt(value: real): int {
                    return Math.max(0, Math.min(editor.gridSize - 1, Math.floor(value / canvas.cell)));
                }
                onPressed: mouse => {
                    canvas.forceActiveFocus();
                    editor.cursorX = cellAt(mouse.x);
                    editor.cursorY = cellAt(mouse.y);
                    editor.remember();
                    editor.paintStroke(editor.cursorX, editor.cursorY, editor.cursorX, editor.cursorY);
                }
                onPositionChanged: mouse => {
                    if (!pressed)
                        return;
                    const x = cellAt(mouse.x);
                    const y = cellAt(mouse.y);
                    if (x !== editor.cursorX || y !== editor.cursorY) {
                        editor.paintStroke(editor.cursorX, editor.cursorY, x, y);
                        editor.cursorX = x;
                        editor.cursorY = y;
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 4
            Repeater {
                model: editor.colors
                delegate: Button {
                    id: swatch
                    required property string modelData
                    Layout.fillWidth: true
                    Layout.minimumWidth: 18
                    Layout.preferredHeight: 22
                    Accessible.name: LocaleService.t("chibi.color", "Color") + " " + modelData
                    onClicked: { editor.ink = modelData; editor.erase = false; }
                    background: Rectangle {
                        radius: 5
                        color: swatch.modelData
                        border.width: swatch.visualFocus || (!editor.erase && editor.pixelColor().toLowerCase() === swatch.modelData.toLowerCase()) ? 2 : 0
                        border.color: "#FFFFFF"
                    }
                }
            }
            EditorButton {
                text: "+"
                Accessible.name: LocaleService.t("chibi.custom_color", "Choose a custom color")
                onClicked: { colorDialog.selectedColor = editor.ink; colorDialog.open(); }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 5
            EditorButton {
                Layout.fillWidth: true
                text: LocaleService.t("chibi.pencil", "Pencil")
                highlighted: !editor.erase
                onClicked: editor.erase = false
            }
            EditorButton {
                Layout.fillWidth: true
                text: LocaleService.t("chibi.eraser", "Eraser")
                highlighted: editor.erase
                onClicked: editor.erase = true
            }
            EditorButton {
                Layout.fillWidth: true
                text: LocaleService.t("chibi.undo", "Undo")
                enabled: editor.undoStack.length > 0 && !editor.saving
                onClicked: editor.undo()
            }
            EditorButton {
                Layout.fillWidth: true
                text: LocaleService.t("chibi.clear", "Clear")
                enabled: editor.hasDrawing && !editor.saving
                onClicked: editor.clearDrawing()
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            TextField {
                id: nameInput
                objectName: "chibi-avatar-name"
                Layout.fillWidth: true
                Layout.preferredHeight: 32
                maximumLength: 32
                placeholderText: LocaleService.t("chibi.avatar_name", "Avatar name")
                color: AppearanceService.colOnSurface
                placeholderTextColor: AppearanceService.colOnSurfaceVariant
                font.family: AppearanceService.fontFamily
                font.pixelSize: 12
                selectByMouse: true
                background: Rectangle {
                    radius: 8
                    color: AppearanceService.colSurfaceContainer
                    border.width: nameInput.activeFocus ? 1 : 0
                    border.color: AppearanceService.colPrimary
                }
            }
            EditorButton {
                objectName: "chibi-avatar-save"
                text: LocaleService.t("chibi.save_and_use", "Save & use")
                highlighted: true
                enabled: editor.hasDrawing && !editor.saving && nameInput.text.trim().length > 0
                onClicked: editor.saveRequested(nameInput.text.trim(), editor.pixels)
            }
        }
    }
}
