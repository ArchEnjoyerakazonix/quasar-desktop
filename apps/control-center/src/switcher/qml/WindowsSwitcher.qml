import QtQuick
import QtQuick.Effects

// Windows-style task switcher: one acrylic panel in the middle of the screen,
// window thumbnails laid out in a wrapping grid inside it.
//
// The traits copied from Windows, deliberately:
//   * the panel hugs its contents instead of filling the screen, so the desktop
//     stays visible around it and the switcher reads as a transient overlay;
//   * the app icon and the window title sit ABOVE the thumbnail, not on it --
//     with several windows of the same app the thumbnails look alike and the
//     title is the only thing that tells them apart;
//   * the selection is a lit backing plate plus a hairline border, not a
//     coloured frame, so it never fights the thumbnail underneath;
//   * hovering a thumbnail reveals a close button in its top-right corner.
Item {
    id: view

    property var config: null
    property var model: null
    property int currentIndex: 0

    signal requestIndex(int index)
    signal requestActivate(int index)
    signal requestClose(int index)

    readonly property int itemCount: model ? (model.count !== undefined ? model.count : 0) : 0

    readonly property int gap: config ? config.gap : 12
    readonly property int pad: 20
    readonly property int inset: 6       // plate padding around the thumbnail
    readonly property bool titles: config ? config.showTitles : true
    readonly property int headerH: titles ? 22 : 0

    readonly property real maxThumbW: config ? config.tileWidth : 240
    readonly property int wantedColumns: config ? Math.max(1, config.columns) : 5

    // The panel is bounded by the screen, never the other way round.
    readonly property real maxPanelW: Math.max(240, width * 0.86)
    readonly property real maxPanelH: Math.max(180, height * 0.80)
    readonly property real innerW: maxPanelW - pad * 2

    // Rows are balanced rather than filled: six windows with room for five in a
    // row become 3 x 2, not 5 + 1 with half the panel empty.
    readonly property int fitColumns: Math.max(1, Math.floor((innerW + gap) / (140 + inset * 2 + gap)))
    readonly property int rowsNeeded: Math.ceil(Math.max(1, itemCount)
                                                / Math.min(wantedColumns, fitColumns))
    readonly property int columnCount: Math.max(1, Math.min(fitColumns, wantedColumns,
                                                Math.ceil(Math.max(1, itemCount) / rowsNeeded)))
    readonly property int rowCount: Math.ceil(Math.max(1, itemCount) / columnCount)

    // The plate is the selection surface; the thumbnail is what the width
    // setting actually names, so the plate is the one that carries the padding.
    readonly property real plateW: Math.min(maxThumbW + inset * 2,
                                            (innerW - gap * (columnCount - 1)) / columnCount)
    readonly property real thumbW: plateW - inset * 2
    readonly property real thumbH: thumbW / (config ? config.aspect : 16 / 10)
    readonly property real plateH: thumbH + headerH + inset * 2

    readonly property real panelOpacity: (config && config.panelOpacity !== undefined)
                                         ? config.panelOpacity : 0.82

    // ---- the panel ---------------------------------------------------------
    Item {
        id: panel

        anchors.centerIn: parent
        width: view.itemCount === 0
               ? 320
               : Math.min(view.maxPanelW,
                          view.pad * 2 + view.columnCount * view.plateW
                          + (view.columnCount - 1) * view.gap)
        height: view.itemCount === 0
                ? 120
                : Math.min(view.maxPanelH,
                           view.pad * 2 + view.rowCount * view.plateH
                           + (view.rowCount - 1) * view.gap)

        Behavior on width {
            NumberAnimation {
                duration: view.config ? view.config.durMedium : 220
                easing.type: Easing.OutCubic
            }
        }
        Behavior on height {
            NumberAnimation {
                duration: view.config ? view.config.durMedium : 220
                easing.type: Easing.OutCubic
            }
        }

        // Drop shadow. The effect redraws its source underneath itself, which is
        // why the plate is a childless rectangle: the grid is a sibling, so the
        // thumbnails never go through the shadow pass.
        MultiEffect {
            anchors.fill: plate
            source: plate
            shadowEnabled: true
            shadowBlur: 1.0
            shadowColor: "black"
            shadowOpacity: 0.45
            shadowVerticalOffset: 10
        }

        Rectangle {
            id: plate

            anchors.fill: parent
            radius: 14
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.10)

            // Acrylic, as far as QML can go on its own: the real blur comes from
            // the compositor, which the host asks for on its layer surface.
            color: {
                const base = view.config ? Qt.darker(view.config.surfaceColor || "#101413", 1.35)
                                         : Qt.rgba(0.043, 0.055, 0.051, 1)
                return Qt.rgba(base.r, base.g, base.b, view.panelOpacity)
            }
        }

        Text {
            anchors.centerIn: parent
            visible: view.itemCount === 0
            text: qsTr("No windows here")
            color: view.config ? view.config.textColor : "white"
            opacity: 0.55
            font.pixelSize: 14
        }

        GridView {
            id: grid

            visible: view.itemCount > 0
            x: view.pad
            y: view.pad
            // Laid out on cell pitch, so the trailing gap of the last column and
            // row has to be added back to the viewport or the panel looks like
            // it has lopsided padding.
            width: panel.width - view.pad * 2 + view.gap
            height: panel.height - view.pad * 2 + view.gap

            cellWidth: view.plateW + view.gap
            cellHeight: view.plateH + view.gap

            model: view.model
            currentIndex: view.currentIndex
            clip: true
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds

            highlightFollowsCurrentItem: true
            highlightMoveDuration: view.config ? view.config.durShort : 120
            highlightRangeMode: GridView.ApplyRange
            preferredHighlightBegin: 0
            preferredHighlightEnd: height - cellHeight

            delegate: Item {
                id: cell

                required property int index
                required property string appId
                required property string title
                required property bool minimized
                required property string thumbnail

                width: grid.cellWidth
                height: grid.cellHeight

                readonly property bool selected: cell.index === view.currentIndex

                // Deterministic per-app tint, the same rule WindowCard uses for
                // its placeholder, so the icon matches the window under it.
                readonly property color tint: {
                    let hash = 0
                    for (let i = 0; i < cell.appId.length; ++i)
                        hash = (hash * 31 + cell.appId.charCodeAt(i)) % 360
                    return Qt.hsla(hash / 360, 0.45, 0.55, 1.0)
                }

                // The plate sits at the cell origin and the pitch carries the
                // gap after it, so nothing ever overhangs the grid viewport --
                // which used to clip the selection border off the edge tiles.
                Rectangle {
                    id: backing

                    width: view.plateW
                    height: view.plateH
                    radius: 8

                    color: cell.selected ? Qt.rgba(1, 1, 1, 0.14)
                                         : (hover.hovered ? Qt.rgba(1, 1, 1, 0.07) : "transparent")
                    border.width: cell.selected ? 1 : 0
                    border.color: Qt.rgba(1, 1, 1, 0.28)

                    Behavior on color {
                        ColorAnimation { duration: view.config ? view.config.durShort : 120 }
                    }
                }

                Column {
                    x: view.inset
                    y: view.inset
                    width: view.thumbW
                    spacing: 4

                    Row {
                        visible: view.titles
                        width: parent.width
                        height: view.headerH - 4
                        spacing: 7

                        Rectangle {
                            width: 15; height: 15; radius: 4
                            color: cell.tint
                            anchors.verticalCenter: parent.verticalCenter
                            opacity: cell.minimized && !cell.selected ? 0.6 : 1.0

                            Text {
                                anchors.centerIn: parent
                                text: cell.appId.length > 0 ? cell.appId.charAt(0).toUpperCase() : "?"
                                color: "white"
                                font.pixelSize: 9
                                font.weight: Font.DemiBold
                            }
                        }

                        Text {
                            width: parent.width - 22
                            anchors.verticalCenter: parent.verticalCenter
                            text: cell.title
                            color: view.config ? view.config.textColor : "white"
                            opacity: cell.selected ? 1.0 : 0.72
                            font.pixelSize: 12
                            elide: Text.ElideRight
                        }
                    }

                    WindowCard {
                        id: shot

                        width: view.thumbW
                        height: view.thumbH

                        config: view.config
                        appId: cell.appId
                        title: cell.title
                        thumbnail: (view.config && view.config.liveThumbnails) ? cell.thumbnail : ""
                        minimized: cell.minimized
                        selected: cell.selected
                        // The title already has a line of its own above the
                        // thumbnail; printing it twice is Windows 10's mistake.
                        showTitle: false

                        Rectangle {
                            id: closeButton

                            anchors { top: parent.top; right: parent.right; margins: 6 }
                            width: 20; height: 20; radius: 10
                            visible: (view.config ? view.config.showCloseButtons : true)
                                     && (hover.hovered || closeHover.hovered)
                            color: closeHover.hovered ? "#C42B1C" : Qt.rgba(0, 0, 0, 0.62)
                            border.width: 1
                            border.color: Qt.rgba(1, 1, 1, 0.18)

                            Text {
                                anchors.centerIn: parent
                                text: "✕"
                                color: "white"
                                font.pixelSize: 10
                            }

                            HoverHandler { id: closeHover }

                            // Closing must not also activate: the tap is consumed
                            // here before the tile's own handler sees it.
                            TapHandler {
                                gesturePolicy: TapHandler.ReleaseWithinBounds
                                onTapped: view.requestClose(cell.index)
                            }
                        }
                    }
                }

                // Pointing at a tile selects it, so clicking is one action rather
                // than select-then-click.
                HoverHandler {
                    id: hover
                    onHoveredChanged: if (hovered && !cell.selected) view.requestIndex(cell.index)
                }

                TapHandler {
                    onTapped: view.requestActivate(cell.index)
                }
            }
        }
    }
}
