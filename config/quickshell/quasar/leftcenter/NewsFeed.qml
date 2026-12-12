pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../services"
import "../widgets"

/**
 * NewsFeed.qml — вкладка «Лента» левой шторки.
 *
 * Сверху ряд источников, под ним список. Щелчок по записи открывает её в
 * браузере и закрывает шторку: читать пост в полосе шириной 392 точки — не
 * чтение, а мучение.
 *
 * unixporn показывается карточками с превью во всю ширину: там сам пост —
 * это картинка, и строка заголовка без неё не говорит ничего. Остальные —
 * строками, с миниатюрой, если она есть.
 */
Item {
    id: root

    /// Вкладку сейчас видно — только тогда есть смысл что-то качать.
    property bool active: false

    property string source: "arch"
    readonly property var items: NewsService.items(root.source)
    readonly property var meta: {
        const all = NewsService.catalog;
        for (let i = 0; i < all.length; i++)
            if (all[i].id === root.source)
                return all[i];
        return all[0];
    }
    readonly property bool gallery: root.source === "unixporn"

    onActiveChanged: {
        if (!root.active)
            return;
        NewsService.refresh(false);
        if (root.source === "arch")
            NewsService.markArchSeen();
    }
    onSourceChanged: {
        list.positionViewAtBeginning();
        if (root.source === "arch")
            NewsService.markArchSeen();
    }

    function open(link: string): void {
        if (!link)
            return;
        Qt.openUrlExternally(link);
        GlobalService.closeLeftCenter();
    }

    component ListScrollBar: ScrollBar {
        policy: ScrollBar.AsNeeded
        active: true
        implicitWidth: 10
        padding: 2
        contentItem: Rectangle {
            implicitWidth: 6
            radius: 3
            color: Qt.alpha(AppearanceService.colOnSurfaceVariant,
                            parent.pressed ? 0.9 : (parent.hovered ? 0.7 : 0.45))
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 8

        // ── источники ───────────────────────────────────────────────────
        //
        // Семь штук в 392 точки не входят, поэтому ряд прокручивается вбок, а
        // колесо мыши над ним листает его, а не список под ним.
        ListView {
            id: chips
            Layout.fillWidth: true
            Layout.preferredHeight: 28
            orientation: ListView.Horizontal
            spacing: 6
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: NewsService.catalog

            WheelHandler {
                onWheel: (event) => {
                    chips.flick(event.angleDelta.y * 8, 0);
                }
            }

            delegate: Rectangle {
                id: chip
                required property var modelData
                readonly property bool current: chip.modelData.id === root.source
                readonly property bool unread: chip.modelData.id === "arch" && NewsService.archUnread

                implicitWidth: chipRow.implicitWidth + 20
                implicitHeight: 28
                radius: 14
                color: chip.current ? Qt.alpha(AppearanceService.colPrimary, 0.22)
                                    : (chipHover.hovered ? Qt.alpha(AppearanceService.colOnSurface, 0.12)
                                                         : Qt.alpha(AppearanceService.colOnSurface, 0.07))
                Behavior on color { ColorAnimation { duration: 120 } }

                Row {
                    id: chipRow
                    anchors.centerIn: parent
                    spacing: 5

                    MaterialSymbol {
                        anchors.verticalCenter: parent.verticalCenter
                        text: chip.modelData.icon
                        iconSize: 14
                        color: chip.current ? AppearanceService.colPrimary : AppearanceService.colOnSurfaceVariant
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: LocaleService.t("feed.tab." + chip.modelData.id, chip.modelData.id)
                        color: AppearanceService.colOnSurface
                        font.family: AppearanceService.fontFamily
                        font.pixelSize: 12
                    }
                }

                // Непрочитанная новость Arch. Точка, а не счётчик: важно само
                // «есть новое», а не сколько.
                Rectangle {
                    visible: chip.unread
                    width: 7; height: 7; radius: 3.5
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.topMargin: 3
                    anchors.rightMargin: 4
                    color: AppearanceService.colError
                }

                HoverHandler { id: chipHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: root.source = chip.modelData.id }
            }
        }

        // ── откуда и когда ──────────────────────────────────────────────
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                Layout.fillWidth: true
                text: LocaleService.t("feed.hint." + root.source, "")
                elide: Text.ElideRight
                color: AppearanceService.colOnSurfaceVariant
                font.family: AppearanceService.fontFamily
                font.pixelSize: 11
            }

            Text {
                text: NewsService.loading ? LocaleService.t("feed.updating", "updating…")
                    : NewsService.isStale(root.source) ? LocaleService.t("feed.offline", "offline · stale")
                    : NewsService.fetched ? (NewsService.ago(NewsService.fetched) + " " + LocaleService.t("feed.ago", "ago")) : ""
                color: NewsService.isStale(root.source) ? AppearanceService.colError
                                                        : AppearanceService.colOnSurfaceVariant
                font.family: AppearanceService.fontFamily
                font.pixelSize: 11
            }

            Rectangle {
                implicitWidth: 24; implicitHeight: 24; radius: 12
                color: refreshHover.hovered ? Qt.alpha(AppearanceService.colOnSurface, 0.12) : "transparent"

                MaterialSymbol {
                    id: refreshGlyph
                    anchors.centerIn: parent
                    text: "refresh"
                    iconSize: 16
                    color: AppearanceService.colOnSurfaceVariant
                    RotationAnimation on rotation {
                        running: NewsService.loading
                        from: 0; to: 360
                        duration: 900
                        loops: Animation.Infinite
                        onStopped: refreshGlyph.rotation = 0
                    }
                }

                HoverHandler { id: refreshHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: NewsService.refresh(true) }
            }
        }

        // ── записи ──────────────────────────────────────────────────────
        ListView {
            id: list
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: root.gallery ? 10 : 6
            boundsBehavior: Flickable.StopAtBounds
            model: root.items
            // Ручка только когда есть куда листать: AsNeeded у этой полосы
            // оставлял её во всю высоту и при десяти записях, что влезали.
            ScrollBar.vertical: ListScrollBar { visible: list.contentHeight > list.height }

            delegate: Loader {
                id: slot
                required property var modelData
                required property int index
                width: list.width - 12
                sourceComponent: root.gallery ? galleryCard : feedRow
            }

            Text {
                anchors.centerIn: parent
                visible: list.count === 0
                width: parent.width - 40
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                text: NewsService.loading ? LocaleService.t("feed.loading", "Loading feed…") : LocaleService.t("feed.empty", "Feed is empty. Click ⟳ to load.")
                color: AppearanceService.colOnSurfaceVariant
                font.family: AppearanceService.fontFamily
                font.pixelSize: 12
            }
        }
    }

    // Строка ленты: миниатюра, если есть, заголовок в две строки, ниже —
    // автор и давность.
    Component {
        id: feedRow

        Rectangle {
            id: row
            readonly property var item: (parent && parent.modelData) || ({})
            implicitHeight: Math.max(rowText.implicitHeight, thumb.visible ? 44 : 0) + 20
            // Своя тонкая рамка у каждой записи: без неё десять заголовков
            // подряд сливались в сплошной текст, и не видно было, где кончается
            // одна новость и начинается другая. Та же подача, что у строк
            // уведомлений справа: едва заметная заливка и волосяная граница.
            radius: 12
            color: rowHover.hovered ? Qt.alpha(AppearanceService.colOnSurface, 0.08)
                                    : Qt.alpha(AppearanceService.colOnSurface, 0.035)
            border.width: 1
            border.color: rowHover.hovered ? Qt.alpha(AppearanceService.colPrimary, 0.35)
                                           : Qt.alpha(AppearanceService.colOnSurface, 0.07)
            Behavior on color { ColorAnimation { duration: 120 } }
            Behavior on border.color { ColorAnimation { duration: 120 } }

            Image {
                id: thumb
                visible: String(row.item.thumb || "").length > 0 && status !== Image.Error
                anchors.left: parent.left
                anchors.leftMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                width: visible ? 44 : 0
                height: 44
                source: row.item.thumb || ""
                sourceSize.width: 88
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                clip: true
            }

            ColumnLayout {
                id: rowText
                anchors.left: thumb.right
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: thumb.visible ? 10 : 12
                anchors.rightMargin: 12
                spacing: 3

                Text {
                    Layout.fillWidth: true
                    text: row.item.title || ""
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    color: AppearanceService.colOnSurface
                    font.family: AppearanceService.fontFamily
                    font.pixelSize: 13
                }
                Text {
                    Layout.fillWidth: true
                    text: [row.item.author, NewsService.ago(row.item.time)]
                          .filter(s => s && String(s).length > 0).join(" · ")
                    elide: Text.ElideRight
                    color: AppearanceService.colOnSurfaceVariant
                    font.family: AppearanceService.fontFamily
                    font.pixelSize: 11
                }
            }

            HoverHandler { id: rowHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.open(row.item.link) }
        }
    }

    // Карточка unixporn: превью во всю ширину, заголовок под ним.
    Component {
        id: galleryCard

        Rectangle {
            id: card
            readonly property var item: (parent && parent.modelData) || ({})
            readonly property bool hasShot: String(card.item.thumb || "").length > 0
            implicitHeight: (card.hasShot ? shot.height : 0) + caption.implicitHeight + 18
            radius: 12
            clip: true
            color: galleryHover.hovered ? Qt.alpha(AppearanceService.colOnSurface, 0.08)
                                        : Qt.alpha(AppearanceService.colOnSurface, 0.035)
            border.width: 1
            border.color: galleryHover.hovered ? Qt.alpha(AppearanceService.colPrimary, 0.35)
                                               : Qt.alpha(AppearanceService.colOnSurface, 0.07)
            Behavior on border.color { ColorAnimation { duration: 120 } }

            Image {
                id: shot
                visible: card.hasShot
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: card.hasShot ? Math.round(width * 9 / 16) : 0
                source: card.item.thumb || ""
                sourceSize.width: 640
                fillMode: Image.PreserveAspectCrop
                asynchronous: true

                Rectangle {
                    anchors.fill: parent
                    visible: shot.status !== Image.Ready
                    color: Qt.alpha(AppearanceService.colOnSurface, 0.06)
                    MaterialSymbol {
                        anchors.centerIn: parent
                        text: "image"
                        iconSize: 22
                        color: AppearanceService.colOnSurfaceVariant
                    }
                }
            }

            ColumnLayout {
                id: caption
                anchors.top: shot.bottom
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: 9
                spacing: 2

                Text {
                    Layout.fillWidth: true
                    text: card.item.title || ""
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    color: AppearanceService.colOnSurface
                    font.family: AppearanceService.fontFamily
                    font.pixelSize: 13
                }
                Text {
                    Layout.fillWidth: true
                    text: [card.item.author, NewsService.ago(card.item.time)]
                          .filter(s => s && String(s).length > 0).join(" · ")
                    elide: Text.ElideRight
                    color: AppearanceService.colOnSurfaceVariant
                    font.family: AppearanceService.fontFamily
                    font.pixelSize: 11
                }
            }

            HoverHandler { id: galleryHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.open(card.item.link) }
        }
    }
}
