import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import QtQuick.Dialogs
import Quasar.App
import Quasar.Core

// Personalization > Wallpaper.
//
// Gallery over file picker: you pick a wallpaper by looking at it. Folders are
// scanned by WallpaperModel and thumbnailed through the shared cache, so the
// grid paints immediately and fills in as thumbnails land.
PageScaffold {
    id: page

    property var meta

    // ---- settings bindings -------------------------------------------------
    SettingsValue { id: mode; path: "desktop.wallpaper.mode" }
    SettingsValue { id: path; path: "desktop.wallpaper.path" }
    SettingsValue { id: folders; path: "desktop.wallpaper.folders" }
    SettingsValue { id: perMonitor; path: "desktop.wallpaper.perMonitor" }
    SettingsValue { id: slideshowOn; path: "desktop.wallpaper.slideshow.enabled" }
    SettingsValue { id: slideshowDir; path: "desktop.wallpaper.slideshow.folder" }
    SettingsValue { id: slideshowMins; path: "desktop.wallpaper.slideshow.intervalMinutes" }
    SettingsValue { id: slideshowRnd; path: "desktop.wallpaper.slideshow.shuffle" }

    property string targetMonitor: ""
    readonly property bool perMonitorMode: mode.value === "perMonitor"

    // In per-monitor mode the effective wallpaper depends on which monitor tab
    // is selected; otherwise there is a single path.
    readonly property string effectivePath: {
        if (perMonitorMode && targetMonitor.length > 0) {
            const map = perMonitor.value || ({})
            return map[targetMonitor] || path.value || ""
        }
        return path.value || ""
    }

    /**
     * One transaction per apply, so undo restores the previous wallpaper in a
     * single step. Per-monitor writes copy the map: mutating the stored object
     * in place would not register as a change.
     */
    function applyWallpaper(localPath) {
        if (perMonitorMode && targetMonitor.length > 0) {
            const map = Object.assign({}, perMonitor.value || ({}))
            map[targetMonitor] = localPath
            Settings.setMany({ "desktop.wallpaper.perMonitor": map })
            wallpapers.applyWallpaper(localPath, targetMonitor)
        } else {
            Settings.setMany({
                "desktop.wallpaper.path": localPath,
                "desktop.wallpaper.mode": "single"
            })
            wallpapers.applyWallpaper(localPath, "")
        }
        wallpapers.currentPath = localPath
    }

    WallpaperModel {
        id: wallpapers
        folders: folders.value || []
        currentPath: page.effectivePath
    }

    // ---- preview -----------------------------------------------------------
    PreviewSurface {
        Layout.fillWidth: true
        aspect: 21 / 9
        wallpaper: page.effectivePath.length > 0
                   ? "file://" + page.effectivePath
                   : ""
        caption: page.effectivePath.length > 0
                 ? page.effectivePath
                 : qsTr("No wallpaper set")
    }

    // Monitor selector, hidden on single-screen systems where it is noise.
    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        visible: Qt.application.screens.length > 1

        Repeater {
            model: Qt.application.screens

            GfButton {
                required property var modelData
                text: modelData.name
                checkable: true
                checked: page.targetMonitor === modelData.name
                onClicked: page.targetMonitor = modelData.name
            }
        }

        Item { Layout.fillWidth: true }

        Text {
            text: page.perMonitorMode ? qsTr("Per-monitor wallpapers")
                                      : qsTr("One wallpaper on all monitors")
            color: Theme.onSurfaceVariantColor
            font.pixelSize: Theme.fsCaption
            font.family: Theme.fontFamily
        }
    }

    // ---- gallery -------------------------------------------------------------
    SettingsGroup {
        title: qsTr("Gallery")

        // Empty state: an unconfigured gallery explains itself instead of
        // showing an empty grid.
        Rectangle {
            Layout.fillWidth: true
            visible: wallpapers.count === 0
            height: 120
            radius: Theme.radiusCard
            color: Theme.surfaceContainer
            border.width: 1
            border.color: Theme.outlineVariant

            ColumnLayout {
                anchors.centerIn: parent
                spacing: 8

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: qsTr("No wallpapers yet")
                    color: Theme.onSurfaceColor
                    font.pixelSize: Theme.fsSubtitle
                    font.family: Theme.fontFamily
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: qsTr("Add a folder to browse it here.")
                    color: Theme.onSurfaceVariantColor
                    font.pixelSize: Theme.fsCaption
                    font.family: Theme.fontFamily
                }

                GfButton {
                    variant: "filled"
                    Layout.alignment: Qt.AlignHCenter
                    text: qsTr("Add folder\u2026")
                    onClicked: addFolderDialog.open()
                }
            }
        }

        GridView {
            id: grid

            Layout.fillWidth: true
            visible: wallpapers.count > 0

            readonly property int columns: Math.max(2, Math.floor(width / 200))

            cellWidth: width / columns
            cellHeight: cellWidth * 0.62 + 26
            // The page itself scrolls; a nested scroller would trap the wheel.
            implicitHeight: Math.ceil(wallpapers.count / columns) * cellHeight
            interactive: false

            model: wallpapers

            delegate: WallpaperTile {
                required property string path
                required property string thumbUrl
                required property string displayName
                required property string resolution
                required property bool isCurrent

                width: grid.cellWidth
                height: grid.cellHeight

                thumbUrl: thumbUrl
                displayName: displayName
                resolution: resolution
                isCurrent: isCurrent

                onClicked: page.applyWallpaper(path)
                onPreviewRequested: {
                    previewDialog.imagePath = path
                    previewDialog.open()
                }
            }
        }

        // Folder chips.
        Flow {
            Layout.fillWidth: true
            spacing: 6

            Repeater {
                model: folders.value || []

                Rectangle {
                    required property string modelData

                    height: 28
                    width: chipRow.width + 20
                    radius: 14
                    color: Theme.surfaceContainerHigh
                    border.width: 1
                    border.color: Theme.outlineVariant

                    Row {
                        id: chipRow
                        anchors.centerIn: parent
                        spacing: 6

                        Text {
                            text: modelData
                            color: Theme.onSurfaceVariantColor
                            font.pixelSize: Theme.fsCaption
                            font.family: Theme.fontFamily
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: "\u2715"
                            color: Theme.onSurfaceVariantColor
                            font.pixelSize: 11
                            anchors.verticalCenter: parent.verticalCenter

                            TapHandler {
                                onTapped: {
                                    const next = (folders.value || []).filter(f => f !== modelData)
                                    folders.value = next
                                }
                            }
                        }
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            GfButton {
                variant: "filled"
                text: qsTr("Add folder\u2026")
                onClicked: addFolderDialog.open()
            }

            GfButton {
                text: qsTr("Choose image\u2026")
                onClicked: pickImageDialog.open()
            }

            Item { Layout.fillWidth: true }

            // Honest progress rather than a spinner that never resolves.
            Text {
                visible: Thumbs.pending > 0
                text: qsTr("Preparing %1 thumbnail(s)\u2026").arg(Thumbs.pending)
                color: Theme.onSurfaceVariantColor
                font.pixelSize: Theme.fsCaption
                font.family: Theme.fontFamily
            }
        }
    }

    // ---- slideshow -------------------------------------------------------------
    SettingsGroup {
        title: qsTr("Slideshow")

        SwitchRow {
            symbol: "motion"
            heading: qsTr("Rotate wallpapers")
            subtitle: qsTr("Change the wallpaper on a timer")
            checked: slideshowOn.value === true
            onToggled: slideshowOn.value = checked
        }

        SettingRow {
            symbol: "folder"
            heading: qsTr("Slideshow folder")
            subtitle: slideshowDir.value || qsTr("Not set")
            enabled: slideshowOn.value === true

            GfButton {
                text: qsTr("Choose\u2026")
                onClicked: slideshowFolderDialog.open()
            }
        }

        SliderRow {
            symbol: "shortcuts"
            heading: qsTr("Change every")
            enabled: slideshowOn.value === true
            from: 1
            to: 480
            stepSize: 1
            suffix: qsTr(" min")
            value: slideshowMins.value ?? 30
            onMoved: slideshowMins.value = value
        }

        SwitchRow {
            symbol: "switcher"
            heading: qsTr("Shuffle")
            subtitle: qsTr("Random order instead of alphabetical")
            enabled: slideshowOn.value === true
            checked: slideshowRnd.value === true
            onToggled: slideshowRnd.value = checked
        }
    }

    // ---- dialogs ---------------------------------------------------------------
    FolderDialog {
        id: addFolderDialog
        title: qsTr("Add a wallpaper folder")
        onAccepted: {
            const local = WallpaperModel.toLocalPath(selectedFolder.toString())
            const current = folders.value || []
            if (!current.includes(local))
                folders.value = current.concat([local])
        }
    }

    FolderDialog {
        id: slideshowFolderDialog
        title: qsTr("Slideshow folder")
        onAccepted: slideshowDir.value = WallpaperModel.toLocalPath(selectedFolder.toString())
    }

    FileDialog {
        id: pickImageDialog
        title: qsTr("Choose a wallpaper")
        nameFilters: [qsTr("Images (*.png *.jpg *.jpeg *.webp *.bmp *.avif *.jxl)")]
        onAccepted: page.applyWallpaper(WallpaperModel.toLocalPath(selectedFile.toString()))
    }

    Dialog {
        id: previewDialog

        property string imagePath: ""

        anchors.centerIn: Overlay.overlay
        width: Math.min(900, page.width * 0.9)
        height: width * 0.62
        modal: true
        title: imagePath

        Image {
            anchors.fill: parent
            source: previewDialog.imagePath.length > 0
                    ? "file://" + previewDialog.imagePath
                    : ""
            fillMode: Image.PreserveAspectFit
            asynchronous: true
        }

        footer: DialogButtonBox {
            GfButton {
                text: qsTr("Set as wallpaper")
                onClicked: {
                    page.applyWallpaper(previewDialog.imagePath)
                    previewDialog.close()
                }
            }

            GfButton {
                text: qsTr("Close")
                onClicked: previewDialog.close()
            }
        }
    }
}
