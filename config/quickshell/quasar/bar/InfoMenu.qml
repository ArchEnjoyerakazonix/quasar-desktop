pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import "../services"
import "../widgets"

BarTextButton {
    id: root

    required property string screenName
    readonly property string menuId: "info"
    readonly property bool menuOpen: root.visible && MenuBarService.isOpen(root.menuId, root.screenName)

    readonly property real cpuPerc: (typeof SystemMonitorService !== "undefined") ? SystemMonitorService.cpuUsage : 0.0
    readonly property int tempC: (typeof SystemMonitorService !== "undefined") ? SystemMonitorService.tempC : -1
    readonly property real ramPerc: (typeof SystemMonitorService !== "undefined") ? SystemMonitorService.memUsage : 0.0
    readonly property real swapPerc: (typeof SystemMonitorService !== "undefined") ? SystemMonitorService.swapUsage : 0.0

    readonly property string memDetail: (typeof SystemMonitorService !== "undefined")
        ? `${SystemMonitorService.memUsedGb.toFixed(1)} / ${SystemMonitorService.memTotalGb.toFixed(1)} GB`
        : "0 / 0 GB"

    readonly property string swapDetail: (typeof SystemMonitorService !== "undefined")
        ? `${SystemMonitorService.swapUsedGb.toFixed(1)} / ${SystemMonitorService.swapTotalGb.toFixed(1)} GB`
        : "0 / 0 GB"

    property string activeTab: "cpu" // "cpu" | "ram" | "ports"
    property string searchQuery: ""
    property int forcePid: 0

    onMenuOpenChanged: {
        ProcessListService.watching = menuOpen;
        if (menuOpen) ProcessListService.refresh();
        else root.forcePid = 0;
    }

    Timer {
        id: forceResetTimer
        interval: 3000
        onTriggered: root.forcePid = 0
    }

    readonly property var filteredRows: {
        const q = root.searchQuery.trim().toLowerCase();
        const src = root.activeTab === "ports"
            ? ProcessListService.ports
            : (root.activeTab === "ram" ? ProcessListService.byMemory : ProcessListService.byCpu);
        if (!src) return [];
        if (q === "") return src;
        return src.filter(item => {
            const nameMatch = String(item.name || "").toLowerCase().includes(q);
            const pidMatch = String(item.pid || "").includes(q);
            const portMatch = root.activeTab === "ports" && String(item.port || "").includes(q);
            return nameMatch || pidMatch || portMatch;
        });
    }

    title: LocaleService.t("bar.info", "Info")
    icon: "info"
    widgetKey: "menu_info"
    active: root.menuOpen

    onClicked: MenuBarService.click(root.menuId, root.screenName)
    onContainsMouseChanged: {
        if (root.containsMouse)
            MenuBarService.hoverSwitch(root.menuId, root.screenName);
    }

    PopupCard {
        id: infoPopup
        anchorItem: root
        weldable: true
        open: root.menuOpen
        cardWidth: Math.max(360, AppearanceService.popup.statusWidth)
        cardPadding: AppearanceService.popup.paddingWide
        contentSpacing: 10
        onDismissed: MenuBarService.close(root.menuId, root.screenName)

        content: [
            PopupHeader {
                icon: "monitoring"
                title: LocaleService.t("bar.resources", "System Resources")
                onCloseRequested: MenuBarService.closeAll()
            },
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 8

                StatBar {
                    label: LocaleService.t("bar.resources.cpu", "CPU")
                    value: root.cpuPerc
                    detail: `${Math.round(root.cpuPerc * 100)}%`
                    barColor: root.cpuPerc > 0.85 ? AppearanceService.colError : AppearanceService.colPrimary
                }
                StatBar {
                    label: LocaleService.t("bar.resources.temp", "CPU Temperature")
                    value: root.tempC > 0 ? Math.min(1.0, root.tempC / 100.0) : 0.0
                    detail: root.tempC > 0 ? `${root.tempC}°C` : "--"
                    barColor: root.tempC > 80 ? AppearanceService.colError : (root.tempC > 65 ? AppearanceService.colSecondary : AppearanceService.colPrimary)
                }
                StatBar {
                    label: LocaleService.t("bar.resources.ram", "Memory (RAM)")
                    value: root.ramPerc
                    detail: root.memDetail
                    barColor: root.ramPerc > 0.9 ? AppearanceService.colError : AppearanceService.colSecondary
                }
                StatBar {
                    label: LocaleService.t("bar.resources.swap", "Swap")
                    value: root.swapPerc
                    detail: root.swapDetail
                    barColor: AppearanceService.colTertiary
                }
            },
            MenuSeparator {},
            // Live Processes & Ports tabs + search
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Repeater {
                    model: [
                        { id: "cpu", label: "CPU" },
                        { id: "ram", label: "RAM" },
                        { id: "ports", label: "Ports (" + ProcessListService.ports.length + ")" }
                    ]

                    Rectangle {
                        id: tabChip
                        required property var modelData
                        readonly property bool selected: root.activeTab === modelData.id
                        implicitWidth: tabTxt.implicitWidth + 16
                        implicitHeight: 24
                        radius: 6
                        color: selected
                            ? Qt.alpha(AppearanceService.colPrimary, 0.22)
                            : (tabHover.containsMouse ? Qt.alpha(AppearanceService.colOnSurface, 0.08) : Qt.alpha(AppearanceService.colOutlineVariant, 0.16))
                        border.width: 1
                        border.color: selected ? Qt.alpha(AppearanceService.colPrimary, 0.55) : "transparent"

                        StyledText {
                            id: tabTxt
                            anchors.centerIn: parent
                            text: tabChip.modelData.label
                            font.pixelSize: AppearanceService.fontSize.tiny
                            font.weight: tabChip.selected ? Font.DemiBold : Font.Normal
                            color: tabChip.selected ? AppearanceService.colPrimary : AppearanceService.colOnSurface
                        }

                        MouseArea {
                            id: tabHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.activeTab = tabChip.modelData.id
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    implicitWidth: 24
                    implicitHeight: 24
                    radius: 6
                    color: refreshHover.containsMouse ? Qt.alpha(AppearanceService.colPrimary, 0.16) : "transparent"
                    MaterialSymbol {
                        anchors.centerIn: parent
                        text: "refresh"
                        iconSize: 15
                        color: AppearanceService.colOnSurfaceVariant
                    }
                    MouseArea {
                        id: refreshHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: ProcessListService.refresh()
                    }
                }
            },
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 26
                radius: 6
                color: Qt.alpha(AppearanceService.colSurfaceContainerHighest, 0.55)
                border.width: 1
                border.color: filterInput.activeFocus ? Qt.alpha(AppearanceService.colPrimary, 0.5) : Qt.alpha(AppearanceService.colOutlineVariant, 0.25)

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 6
                    spacing: 6

                    MaterialSymbol {
                        text: "search"
                        iconSize: 14
                        color: AppearanceService.colOnSurfaceVariant
                    }

                    TextInput {
                        id: filterInput
                        Layout.fillWidth: true
                        text: root.searchQuery
                        onTextChanged: root.searchQuery = text
                        color: AppearanceService.colOnSurface
                        font.pixelSize: AppearanceService.fontSize.tiny
                        font.family: AppearanceService.fontFamilyMono
                        clip: true
                        selectByMouse: true

                        StyledText {
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            text: root.activeTab === "ports" ? "Filter port, process, PID…" : "Filter process or PID…"
                            font.pixelSize: AppearanceService.fontSize.tiny
                            color: Qt.alpha(AppearanceService.colOnSurfaceVariant, 0.65)
                            visible: filterInput.text.length === 0
                        }
                    }

                    StyledText {
                        text: "×"
                        visible: root.searchQuery.length > 0
                        font.pixelSize: 13
                        color: AppearanceService.colOnSurfaceVariant
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { filterInput.text = ""; root.searchQuery = ""; }
                        }
                    }
                }
            },
            Flickable {
                Layout.fillWidth: true
                implicitHeight: Math.min(188, Math.max(56, procListCol.implicitHeight))
                contentHeight: procListCol.implicitHeight
                clip: true

                ColumnLayout {
                    id: procListCol
                    width: parent.width
                    spacing: 4

                    StyledText {
                        visible: root.filteredRows.length === 0
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: ProcessListService.ready ? "Nothing matches" : "Loading…"
                        font.pixelSize: AppearanceService.fontSize.tiny
                        color: AppearanceService.colOnSurfaceVariant
                    }

                    Repeater {
                        model: root.filteredRows

                        Rectangle {
                            id: procRow
                            required property var modelData
                            readonly property bool isPorts: root.activeTab === "ports"
                            readonly property bool canKill: modelData.pid > 0
                            readonly property bool isForce: canKill && root.forcePid === modelData.pid
                            Layout.fillWidth: true
                            implicitHeight: 28
                            radius: 6
                            color: rowHover.hovered
                                ? Qt.alpha(AppearanceService.colOnSurface, 0.06)
                                : Qt.alpha(AppearanceService.colSurfaceContainerHighest, 0.28)

                            HoverHandler { id: rowHover }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 6
                                spacing: 6

                                Rectangle {
                                    visible: procRow.isPorts
                                    implicitWidth: portBadgeTxt.implicitWidth + 10
                                    implicitHeight: 18
                                    radius: 4
                                    color: Qt.alpha(AppearanceService.colPrimary, 0.18)

                                    StyledText {
                                        id: portBadgeTxt
                                        anchors.centerIn: parent
                                        text: procRow.isPorts ? (":" + procRow.modelData.port) : ""
                                        font.family: AppearanceService.fontFamilyMono
                                        font.pixelSize: AppearanceService.fontSize.tiny
                                        font.weight: Font.Bold
                                        color: AppearanceService.colPrimary
                                    }
                                }

                                StyledText {
                                    Layout.fillWidth: true
                                    text: procRow.modelData.name
                                    font.pixelSize: AppearanceService.fontSize.small
                                    color: AppearanceService.colOnSurface
                                    elide: Text.ElideRight
                                }

                                StyledText {
                                    text: procRow.isPorts
                                        ? (procRow.modelData.proto + (procRow.canKill ? (" · " + procRow.modelData.pid) : " · root"))
                                        : ("#" + procRow.modelData.pid)
                                    font.family: AppearanceService.fontFamilyMono
                                    font.pixelSize: AppearanceService.fontSize.tiny
                                    color: AppearanceService.colOnSurfaceVariant
                                }

                                StyledText {
                                    visible: !procRow.isPorts
                                    Layout.minimumWidth: 52
                                    horizontalAlignment: Text.AlignRight
                                    text: root.activeTab === "ram"
                                        ? (procRow.modelData.rssGb >= 1
                                            ? procRow.modelData.rssGb.toFixed(1) + " GB"
                                            : Math.round(procRow.modelData.rssGb * 1024) + " MB")
                                        : (Number(procRow.modelData.cpu || 0).toFixed(1) + "%")
                                    font.family: AppearanceService.fontFamilyMono
                                    font.pixelSize: AppearanceService.fontSize.tiny
                                    font.weight: Font.DemiBold
                                    color: (!procRow.isPorts && root.activeTab === "cpu" && procRow.modelData.cpu > 50)
                                        ? AppearanceService.colError
                                        : AppearanceService.colOnSurface
                                }

                                Rectangle {
                                    visible: procRow.canKill
                                    implicitWidth: procRow.isForce ? 46 : 30
                                    implicitHeight: 20
                                    radius: 4
                                    color: killBtnArea.containsMouse || procRow.isForce
                                        ? Qt.alpha(AppearanceService.colError, procRow.isForce ? 0.30 : 0.16)
                                        : Qt.alpha(AppearanceService.colOutlineVariant, 0.20)

                                    StyledText {
                                        anchors.centerIn: parent
                                        text: procRow.isForce ? "Force" : "Kill"
                                        font.pixelSize: 10
                                        font.weight: Font.DemiBold
                                        color: killBtnArea.containsMouse || procRow.isForce
                                            ? AppearanceService.colError
                                            : AppearanceService.colOnSurfaceVariant
                                    }

                                    MouseArea {
                                        id: killBtnArea
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            const pid = procRow.modelData.pid;
                                            if (root.forcePid === pid) {
                                                ProcessListService.killProcess(pid, true);
                                                root.forcePid = 0;
                                            } else {
                                                ProcessListService.killProcess(pid, false);
                                                root.forcePid = pid;
                                                forceResetTimer.restart();
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            },
            MenuSeparator {},
            MenuItemRow {
                icon: "speed"
                label: LocaleService.t("bar.resources.activity", "Open Activity Monitor (btop)")
                strong: true
                onTriggered: {
                    MenuBarService.closeAll();
                    Quickshell.execDetached(["kitty", "--title", "Activity Monitor (btop)", "-e", "btop"]);
                }
            }
        ]
    }
}
