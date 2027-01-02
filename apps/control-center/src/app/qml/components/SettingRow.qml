import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quasar.App
import Quasar.Core

AbstractButton {
    id: row

    property string symbol: ""
    property string heading: ""
    property string subtitle: ""
    property string highlightKey: ""
    property bool interactive: false
    property bool showChevron: false
    default property alias trailing: trailingRow.data

    readonly property bool flashing: highlightKey.length > 0 && Nav.highlightKey === highlightKey

    // A row found through search is useless if it flashes below the fold.
    onFlashingChanged: if (flashing) Qt.callLater(row.revealInScaffold)

    function revealInScaffold() {
        var item = row
        while (item.parent) {
            item = item.parent
            if (item instanceof Flickable) {
                var pos = row.mapToItem(item.contentItem, 0, 0).y
                var target = Math.max(0, Math.min(pos - item.height / 3,
                                                  item.contentHeight - item.height))
                if (Math.abs(item.contentY - target) > 2)
                    item.contentY = target
                return
            }
        }
    }

    Layout.fillWidth: true
    // Строка в две строки текста — это минимум, а не потолок. Длинная подпись
    // раньше обрезалась многоточием, и обрезалось у неё как раз то, ради чего
    // она написана: «Overridden while …» — условие, при котором настройка не
    // действует. Подпись, которая молчит именно там, где должна предупредить,
    // хуже отсутствующей.
    implicitHeight: subtitle.length > 0
        ? Math.max(Theme.rowHeightTwoLine, labels.implicitHeight + 18)
        : Theme.rowHeight
    hoverEnabled: interactive
    focusPolicy: interactive ? Qt.StrongFocus : Qt.NoFocus

    function focusNextSibling(forward) {
        var pageRoot = row
        while (pageRoot.parent && pageRoot.parent.parent) {
            pageRoot = pageRoot.parent
        }

        var allFocusables = []
        function collectFocusables(item) {
            if (!item || !item.visible) return
            if (item.focusPolicy === Qt.StrongFocus && (item.interactive !== false)) {
                allFocusables.push(item)
            }
            if (item.children) {
                for (var i = 0; i < item.children.length; ++i) {
                    collectFocusables(item.children[i])
                }
            }
        }
        collectFocusables(pageRoot)

        var idx = allFocusables.indexOf(row)
        if (idx !== -1) {
            var targetIdx = forward ? (idx + 1) : (idx - 1)
            if (targetIdx >= 0 && targetIdx < allFocusables.length) {
                allFocusables[targetIdx].forceActiveFocus()
                return
            }
        }

        var nextChain = row.nextItemInFocusChain(forward)
        if (nextChain && nextChain !== row) {
            nextChain.forceActiveFocus()
        }
    }

    Keys.onDownPressed: event => {
        row.focusNextSibling(true)
        event.accepted = true
    }
    Keys.onUpPressed: event => {
        row.focusNextSibling(false)
        event.accepted = true
    }
    Keys.onLeftPressed: event => {
        var prev = row.nextItemInFocusChain(false)
        if (prev && prev !== row) {
            prev.forceActiveFocus()
            event.accepted = true
        }
    }
    Keys.onReturnPressed: event => {
        if (row.interactive) {
            row.clicked()
            event.accepted = true
        }
    }
    Keys.onEnterPressed: event => {
        if (row.interactive) {
            row.clicked()
            event.accepted = true
        }
    }
    Keys.onSpacePressed: event => {
        if (row.interactive) {
            row.clicked()
            event.accepted = true
        }
    }

    background: Rectangle {
        radius: Theme.radiusCard
        color: row.interactive && row.pressed ? Theme.pressedLayer
             : row.interactive && row.hovered ? Theme.surfaceContainerHigh
                                              : Theme.surfaceContainer
        Behavior on color { ColorAnimation { duration: Theme.durShort } }

        border.width: row.flashing || row.activeFocus ? 2 : (Theme.isLiquidGlass ? 1 : 0)
        border.color: row.flashing ? Theme.error
                    : row.activeFocus ? Theme.primary
                    : Theme.outlineVariant

        SequentialAnimation on opacity {
            running: row.flashing && !Theme.reduceMotion
            loops: 3
            NumberAnimation { to: 0.72; duration: 260 }
            NumberAnimation { to: 1.0;  duration: 260 }
        }
    }

    contentItem: RowLayout {
        spacing: 14

        GfIcon {
            name: row.symbol
            size: Theme.iconSize
            color: Theme.primary
            visible: row.symbol.length > 0
            Layout.leftMargin: 8
            Layout.alignment: Qt.AlignVCenter
        }

        ColumnLayout {
            id: labels
            spacing: 1
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter

            Text {
                text: row.heading
                color: Theme.onSurfaceColor
                font.pixelSize: Theme.fsBody
                // Заголовок остаётся в одну строку: он короткий, и растить
                // строку ради него незачем.
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
            Text {
                text: row.subtitle
                visible: row.subtitle.length > 0
                color: Theme.onSurfaceVariantColor
                font.pixelSize: Theme.fsCaption
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }
        }

        RowLayout {
            id: trailingRow
            spacing: 10
            Layout.rightMargin: row.showChevron ? 0 : 14
            Layout.alignment: Qt.AlignVCenter
        }

        GfIcon {
            visible: row.showChevron
            name: "chevron-right"
            color: Theme.onSurfaceVariantColor
            size: 16
            Layout.rightMargin: 14
            Layout.alignment: Qt.AlignVCenter
        }
    }
}
