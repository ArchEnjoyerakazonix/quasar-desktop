pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../services"
import "../widgets"

/**
 * UpdatesCard.qml — сколько ждёт обновления и что пишут в новостях Arch.
 *
 * Эти две вещи стоят вместе не случайно. Перед `pacman -Syu` Arch просит
 * читать новости: там пишут, когда обновление требует ручного вмешательства.
 * Поэтому непрочитанная новость показывается прямо над кнопкой «Обновить», а
 * не где-то во вкладке ленты, куда перед обновлением никто не заглянет.
 */
ColumnLayout {
    id: root

    Layout.fillWidth: true
    spacing: 8

    signal newsRequested()

    readonly property var latestNews: {
        const list = NewsService.items("arch");
        return list.length > 0 ? list[0] : null;
    }

    property bool collapsed: false

    // ── Внешний заголовок секции (как в Web) ──────────────────────────────
    RowLayout {
        Layout.fillWidth: true

        Item {
            Layout.fillWidth: true
            implicitHeight: 24

            RowLayout {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6

                MaterialSymbol {
                    text: root.collapsed ? "chevron_right" : "expand_more"
                    iconSize: 16
                    color: AppearanceService.colOnSurfaceVariant
                }

                Text {
                    text: "System Updates"
                    font.family: AppearanceService.fontFamily
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    color: AppearanceService.colOnSurface
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.collapsed = !root.collapsed
            }
        }

        // Перепроверить (кнопка справа от заголовка)
        Rectangle {
            visible: !UpdatesService.updating
            implicitWidth: 20; implicitHeight: 20; radius: 5
            color: recheckHover.hovered ? Qt.rgba(1, 1, 1, 0.12) : "transparent"

            MaterialSymbol {
                id: recheckGlyph
                anchors.centerIn: parent
                text: "refresh"
                iconSize: 13
                color: AppearanceService.colOnSurfaceVariant
                RotationAnimation on rotation {
                    running: UpdatesService.checking
                    from: 0; to: 360; duration: 900
                    loops: Animation.Infinite
                    onStopped: recheckGlyph.rotation = 0
                }
            }

            HoverHandler { id: recheckHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: UpdatesService.refresh(true) }
        }
    }

    // ── Тело карточки ─────────────────────────────────────────────────────
    Rectangle {
        Layout.fillWidth: true
        visible: !root.collapsed
        implicitHeight: col.implicitHeight + 20
        radius: AppearanceService.isLiquidGlass ? 20 : 16
        color: AppearanceService.isLiquidGlass ? AppearanceService.glassCardFill : AppearanceService.colSurfaceContainerHigh
        border.width: 1
        border.color: AppearanceService.isLiquidGlass ? AppearanceService.glassRimSoft : Qt.rgba(1, 1, 1, 0.06)
        clip: true

        LiquidGlassOverlay {
            radius: parent.radius
            sheenOpacity: 0.12
            showBorder: false
        }

        ColumnLayout {
            id: col
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 10
            spacing: 8

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                MaterialSymbol {
                    text: UpdatesService.updating ? "sync" : (UpdatesService.total > 0 ? "system_update_alt" : "verified")
                    iconSize: 18
                    color: UpdatesService.updating ? AppearanceService.colPrimary : (UpdatesService.total > 0 ? AppearanceService.colPrimary : "#26A69A")

                    RotationAnimation on rotation {
                        running: UpdatesService.updating
                        from: 0; to: 360; duration: 1200
                        loops: Animation.Infinite
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1

                    Text {
                        Layout.fillWidth: true
                        text: UpdatesService.updating ? (LocaleService.currentLanguage === "ru" ? "Обновление системы…" : "Updating system…")
                            : (UpdatesService.checking && !UpdatesService.checked ? LocaleService.t("updates.checking", "Checking updates…")
                            : UpdatesService.total === 0 ? LocaleService.t("updates.uptodate", "System up to date")
                            : UpdatesService.total + " " + root.plural(UpdatesService.total))
                        color: AppearanceService.colOnSurface
                        font.family: AppearanceService.fontFamily
                        font.pixelSize: 12
                        font.weight: Font.Medium
                    }
                    Text {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: UpdatesService.updating ? (LocaleService.currentLanguage === "ru" ? "Фоновая установка пакетов…" : "Installing packages in background…")
                            : (UpdatesService.error.length > 0 ? UpdatesService.error
                            : "pacman " + UpdatesService.repo + " · AUR " + UpdatesService.aur)
                        color: UpdatesService.error.length > 0 ? AppearanceService.colError
                                                               : AppearanceService.colOnSurfaceVariant
                        font.family: AppearanceService.fontFamily
                        font.pixelSize: 10
                    }
                }

                Rectangle {
                    visible: UpdatesService.total > 0 || UpdatesService.updating
                    implicitWidth: upRow.implicitWidth + 20
                    implicitHeight: 26
                    radius: 13
                    opacity: UpdatesService.updating ? 0.75 : 1.0
                    color: upHover.hovered && !UpdatesService.updating ? Qt.lighter(AppearanceService.colPrimary, 1.1) : AppearanceService.colPrimary

                    Row {
                        id: upRow
                        anchors.centerIn: parent
                        spacing: 5

                        MaterialSymbol {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: UpdatesService.updating
                            text: "progress_activity"
                            iconSize: 13
                            color: AppearanceService.colOnPrimary
                            RotationAnimation on rotation {
                                running: UpdatesService.updating
                                from: 0; to: 360; duration: 900
                                loops: Animation.Infinite
                            }
                        }

                        Text {
                            id: upLabel
                            anchors.verticalCenter: parent.verticalCenter
                            text: UpdatesService.updating ? (LocaleService.currentLanguage === "ru" ? "Обновление…" : "Updating…")
                                                          : LocaleService.t("updates.update_btn", "Update")
                            color: AppearanceService.colOnPrimary
                            font.family: AppearanceService.fontFamily
                            font.pixelSize: 11
                            font.weight: Font.Medium
                        }
                    }

                    HoverHandler { id: upHover; cursorShape: UpdatesService.updating ? Qt.ArrowCursor : Qt.PointingHandCursor }
                    TapHandler {
                        enabled: !UpdatesService.updating
                        onTapped: {
                            UpdatesService.upgrade();
                        }
                    }
                }
            }

            // Непрочитанная новость Arch — над кнопкой, пока её не открыли.
            Rectangle {
                visible: NewsService.archUnread && root.latestNews !== null
                Layout.fillWidth: true
                implicitHeight: newsRow.implicitHeight + 14
                radius: 10
                color: Qt.alpha(AppearanceService.colError, newsHover.hovered ? 0.20 : 0.13)

                RowLayout {
                    id: newsRow
                    anchors.fill: parent
                    anchors.margins: 7
                    anchors.leftMargin: 9
                    spacing: 8

                    MaterialSymbol {
                        text: "campaign"
                        iconSize: 16
                        color: AppearanceService.colError
                    }
                    Text {
                        Layout.fillWidth: true
                        text: root.latestNews ? (LocaleService.t("updates.arch_news", "Arch news: ") + root.latestNews.title) : ""
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                        color: AppearanceService.colOnSurface
                        font.family: AppearanceService.fontFamily
                        font.pixelSize: 12
                    }
                }

                HoverHandler { id: newsHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: root.newsRequested() }
            }
        }
    }

    function plural(n: int): string {
        const lang = LocaleService.currentLanguage;
        if (lang === "en") {
            return n === 1 ? "update" : "updates";
        }
        if (lang === "zh") {
            return "个更新";
        }
        const m10 = n % 10, m100 = n % 100;
        if (m10 === 1 && m100 !== 11) return "обновление";
        if (m10 >= 2 && m10 <= 4 && (m100 < 12 || m100 > 14)) return "обновления";
        return "обновлений";
    }
}
