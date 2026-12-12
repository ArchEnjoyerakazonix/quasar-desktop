pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "../services"
import "../widgets"

ColumnLayout {
    id: gallery

    required property var avatars
    required property string selectedAvatar
    required property string libraryPath
    required property string petDirectory
    required property bool connected
    required property bool busy
    property string openPanel: ""
    property string deleteCandidate: ""
    property bool hasOutfits: false
    property string selectedOutfit: ""
    property bool editChoiceOpen: false
    property string editError: ""
    readonly property var current: avatars.find(avatar => avatar.id === selectedAvatar)
        || {id: "castorice", name: "Castorice", kind: "animated"}

    signal selectRequested(string avatar)
    signal editRequested(string avatar)
    signal deleteRequested(string avatar)
    signal saveRequested(string name, var pixels)
    signal published()
    signal restoreBuiltinsRequested()

    onSelectedAvatarChanged: { gallery.deleteCandidate = ""; gallery.hasOutfits = false; gallery.selectedOutfit = ""; gallery.editChoiceOpen = false; gallery.editError = ""; }
    onOpenPanelChanged: gallery.deleteCandidate = ""

    function togglePanel(panel: string): void {
        gallery.openPanel = gallery.openPanel === panel ? "" : panel;
    }

    function startEditing(drawing: var): void {
        editor.loadDrawing(drawing);
        gallery.openPanel = "builder";
    }

    spacing: 7

    FileView {
        id: outfitManifest
        path: /^custom-[0-9a-f]{32}$/.test(gallery.selectedAvatar) ? gallery.libraryPath + "/" + gallery.selectedAvatar + "/avatar.json" : ""
        watchChanges: true
        onFileChanged: reload()
        onLoaded: { try { const data = JSON.parse(text()); gallery.hasOutfits = (data.outfits || []).includes("classic"); gallery.selectedOutfit = data.active_outfit === "classic" ? "/outfits/classic" : ""; } catch (e) { gallery.hasOutfits = false; gallery.selectedOutfit = ""; } }
        onLoadFailed: { gallery.hasOutfits = false; gallery.selectedOutfit = ""; }
    }
    Process {
        id: outfitProcess
        command: ["python3", gallery.petDirectory + "/avatar_outfits.py", gallery.selectedAvatar]
        stdout: StdioCollector { onStreamFinished: { try { const result = JSON.parse(text); if (!result.ok) console.warn(result.error); } catch (e) { console.warn("Could not switch outfit"); } } }
    }
    Process {
        id: pixelImport
        property string requestedAvatar: ""
        command: ["python3", gallery.petDirectory + "/avatar_pixel_import.py", requestedAvatar]
        stdout: StdioCollector { onStreamFinished: {
            try {
                const result = JSON.parse(text);
                if (!result.ok) { gallery.editError = result.error || "Unable to open pixel editor"; return; }
                if (pixelImport.requestedAvatar === gallery.selectedAvatar) gallery.startEditing(result.drawing);
            } catch (e) { gallery.editError = "Unable to open pixel editor"; }
        } }
    }

    component Portrait: Image {
        id: portrait
        required property string avatarId
        readonly property bool pixelArt: /^pixel-[0-9a-f]{32}$/.test(avatarId)
        readonly property bool customArt: /^custom-[0-9a-f]{32}$/.test(avatarId)
        readonly property string builtInPath: Quickshell.env("HOME") + "/.config/quickshell/chibi-pet/assets/"
        property string outfitPath: ""
        property string previewImage: "idle.png"
        property real previewScale: 1
        FileView {
            path: portrait.customArt ? gallery.libraryPath + "/" + portrait.avatarId + "/avatar.json" : ""
            watchChanges: true
            onFileChanged: reload()
            onLoaded: { try { const data = JSON.parse(text()); portrait.outfitPath = data.active_outfit === "classic" ? "/outfits/classic" : ""; portrait.previewImage = !portrait.outfitPath && /^idle-preview-v[0-9]+\.png$/.test(data.preview_image || "") ? data.preview_image : "idle.png"; portrait.previewScale = Math.max(1, Math.min(1.15, Number(data.preview_scale) || 1)); } catch(e) { portrait.outfitPath = ""; portrait.previewImage = "idle.png"; portrait.previewScale = 1; } }
            onLoadFailed: { portrait.outfitPath = ""; portrait.previewImage = "idle.png"; portrait.previewScale = 1; }
        }
        source: customArt ? "file://" + gallery.libraryPath + "/" + avatarId + outfitPath + "/" + previewImage : pixelArt ? "file://" + gallery.libraryPath + "/" + avatarId + ".png"
            : "file://" + builtInPath + (avatarId === "violet-classic" ? "chibi-v1.png"
                : avatarId === "castorice" ? "castorice-states-v1.png"
                : avatarId === "castoria" ? "castoria-states-v1.png"
                : avatarId === "rin-tohsaka" ? "rin-states-v3.png"
                : avatarId === "hiyuki" ? "hiyuki-states-v1.png"
                : avatarId === "kurumi" ? "kurumi-states-v1.png"
                : avatarId === "sparkle" ? "sparkle-states-v1.png" : "chibi-states.png")
        sourceClipRect: !pixelArt && !customArt && avatarId !== "violet-classic" ? Qt.rect(0, 0, 543, 724) : Qt.rect(0, 0, 0, 0)
        fillMode: Image.PreserveAspectFit
        scale: previewScale
        smooth: !pixelArt
    }

    component PanelButton: Button {
        id: panelBtn
        leftPadding: 12
        rightPadding: 12
        font.family: AppearanceService.fontFamily
        font.pixelSize: 12
        contentItem: Text {
            text: panelBtn.text
            color: panelBtn.enabled ? AppearanceService.colOnSurface : AppearanceService.colOnSurfaceVariant
            font: panelBtn.font
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            implicitHeight: 34
            radius: 10
            color: Qt.alpha(AppearanceService.colOnSurface, panelBtn.hovered || panelBtn.down ? 0.13 : 0.07)
            border.width: panelBtn.visualFocus ? 1 : 0
            border.color: AppearanceService.colPrimary
        }
    }

    component GalleryButton: Button {
        id: button
        property string glyph: ""
        font.family: AppearanceService.fontFamily
        font.pixelSize: 12
        padding: 8
        contentItem: RowLayout {
            spacing: 6
            Item { Layout.fillWidth: true }
            MaterialSymbol {
                visible: button.glyph.length > 0
                text: button.glyph
                iconSize: 16
                color: button.highlighted ? AppearanceService.colPrimary : AppearanceService.colOnSurfaceVariant
            }
            Text {
                text: button.text
                font: button.font
                color: AppearanceService.colOnSurface
                verticalAlignment: Text.AlignVCenter
            }
            Item { Layout.fillWidth: true }
        }
        background: Rectangle {
            implicitHeight: 35
            radius: 9
            color: Qt.alpha(button.highlighted ? AppearanceService.colPrimary : AppearanceService.colOnSurface,
                            button.hovered || button.highlighted ? 0.16 : 0.07)
            border.width: button.visualFocus ? 2 : 0
            border.color: AppearanceService.colPrimary
        }
    }

    PanelButton {
        objectName: "chibi-avatar-library"
        Layout.fillWidth: true
        text: gallery.openPanel === "library"
              ? ("▾  " + LocaleService.t("chibi.avatars", "Avatars"))
              : ("▸  " + LocaleService.t("chibi.avatars", "Avatars"))
        onClicked: gallery.openPanel = gallery.openPanel ? "" : "library"
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: libraryContents.implicitHeight + 16
        visible: gallery.openPanel === "library"
        radius: 12
        color: Qt.alpha(AppearanceService.colOnSurface, 0.045)

        ColumnLayout {
            id: libraryContents
            anchors.fill: parent
            anchors.margins: 8
            spacing: 6

            GridLayout {
                Layout.fillWidth: true
                columns: 3
                columnSpacing: 6
                rowSpacing: 6

                Repeater {
                    model: gallery.openPanel === "library" ? gallery.avatars : []
                    delegate: Button {
                        id: card
                        required property var modelData
                        readonly property bool selected: modelData.id === gallery.selectedAvatar
                        objectName: "chibi-avatar-" + modelData.id
                        Layout.fillWidth: true
                        Layout.preferredWidth: 96
                        Layout.preferredHeight: 106
                        enabled: gallery.connected && !gallery.busy
                        padding: 4
                        hoverEnabled: true
                        Accessible.name: modelData.name
                        Accessible.description: selected ? LocaleService.t("chibi.current_avatar", "Current avatar") : LocaleService.t("chibi.use_avatar", "Use this avatar")
                        onClicked: if (!selected) gallery.selectRequested(modelData.id)

                        background: Rectangle {
                            radius: 9
                            color: Qt.alpha(card.selected ? AppearanceService.colPrimary : AppearanceService.colOnSurface,
                                            card.hovered || card.selected ? 0.15 : 0.07)
                            border.width: card.visualFocus ? 2 : (card.selected ? 1 : 0)
                            border.color: AppearanceService.colPrimary
                        }

                        contentItem: ColumnLayout {
                            spacing: 2

                            Portrait {
                                Layout.alignment: Qt.AlignHCenter
                                Layout.preferredWidth: 72
                                Layout.preferredHeight: 72
                                avatarId: card.modelData.id
                            }

                            Text {
                                Layout.fillWidth: true
                                text: card.modelData.name
                                elide: Text.ElideRight
                                horizontalAlignment: Text.AlignHCenter
                                color: card.selected ? AppearanceService.colPrimary : AppearanceService.colOnSurface
                                font.family: AppearanceService.fontFamily
                                font.pixelSize: 11
                                font.weight: card.selected ? Font.DemiBold : Font.Normal
                            }
                        }
                    }
                }
            }

            GalleryButton {
                objectName: "chibi-avatar-builder"
                Layout.fillWidth: true
                text: LocaleService.t("chibi.pixel_builder", "Pixel builder")
                glyph: "grid_on"
                onClicked: gallery.openPanel = "builder"
            }

            AvatarCreator {
                id: creator
                Layout.fillWidth: true
                petDirectory: gallery.petDirectory
                onPublished: gallery.published()
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6
                visible: gallery.current.kind === "pixel" || gallery.current.kind === "custom" || gallery.current.kind === "animated"

                GalleryButton {
                    Layout.fillWidth: true
                    objectName: "chibi-avatar-edit"
                    visible: true
                    text: "Edit"
                    glyph: "edit"
                    onClicked: { gallery.editChoiceOpen = !gallery.editChoiceOpen; gallery.editError = ""; }
                }

                GalleryButton {
                    objectName: "chibi-avatar-change-clothes"
                    Layout.fillWidth: true
                    visible: gallery.hasOutfits
                    enabled: !outfitProcess.running && !gallery.busy
                    text: "Change clothes"
                    glyph: "checkroom"
                    onClicked: outfitProcess.running = true
                }

                GalleryButton {
                    objectName: "chibi-avatar-delete"
                    Layout.fillWidth: true
                    visible: true
                    enabled: gallery.connected && !gallery.busy
                    text: gallery.deleteCandidate === gallery.selectedAvatar ? LocaleService.t("chibi.confirm", "Confirm") : LocaleService.t("chibi.delete", "Delete")
                    glyph: "delete"
                    Accessible.name: gallery.deleteCandidate === gallery.selectedAvatar
                        ? LocaleService.t("chibi.confirm_delete", "Confirm deletion of %1").arg(gallery.current.name) : LocaleService.t("chibi.delete_name", "Delete %1").arg(gallery.current.name)
                    onClicked: {
                        if (gallery.deleteCandidate === gallery.selectedAvatar) {
                            gallery.deleteRequested(gallery.deleteCandidate);
                            gallery.deleteCandidate = "";
                        } else {
                            gallery.deleteCandidate = gallery.selectedAvatar;
                        }
                    }
                }

                GalleryButton {
                    visible: gallery.deleteCandidate === gallery.selectedAvatar
                    enabled: !gallery.busy
                    text: LocaleService.t("chibi.cancel", "Cancel")
                    onClicked: gallery.deleteCandidate = ""
                }
            }

            RowLayout {
                Layout.fillWidth: true
                visible: gallery.editChoiceOpen
                spacing: 6
                GalleryButton {
                    Layout.fillWidth: true
                    objectName: "chibi-edit-pixel"
                    enabled: !pixelImport.running && !gallery.busy
                    text: "Pixel editor"
                    glyph: "grid_on"
                    onClicked: {
                        gallery.editError = "";
                        pixelImport.requestedAvatar = gallery.selectedAvatar;
                        pixelImport.running = true;
                    }
                }
                GalleryButton {
                    Layout.fillWidth: true
                    objectName: "chibi-edit-ai"
                    text: "AI editor"
                    glyph: "auto_fix_high"
                    onClicked: {
                        const id = gallery.selectedAvatar;
                        const names = {"castorice":"castorice-states-v1.png", "castoria":"castoria-states-v1.png", "rin-tohsaka":"rin-states-v3.png", "hiyuki":"hiyuki-states-v1.png", "kurumi":"kurumi-states-v1.png", "sparkle":"sparkle-states-v1.png"};
                        const reference = gallery.current.kind === "pixel" ? gallery.libraryPath + "/" + id + ".png"
                            : gallery.current.kind === "custom" ? gallery.libraryPath + "/" + id + gallery.selectedOutfit + "/idle.png"
                            : gallery.petDirectory + "/assets/" + (names[id] || "chibi-states.png");
                        gallery.editChoiceOpen = false;
                        creator.startEditing(gallery.current.name, reference);
                    }
                }
            }
            Text {
                Layout.fillWidth: true
                visible: gallery.editChoiceOpen || gallery.editError.length > 0
                text: gallery.editError || "Pixel editor creates a static 24 × 24 copy. AI editor creates a new animated avatar."
                wrapMode: Text.WordWrap
                color: gallery.editError ? AppearanceService.colError : AppearanceService.colOnSurfaceVariant
                font.family: AppearanceService.fontFamily
                font.pixelSize: 11
            }

            Text {
                Layout.fillWidth: true
                visible: gallery.deleteCandidate === gallery.selectedAvatar
                text: gallery.current.kind === "animated" ? "Remove this built-in avatar from the list? You can restore it later." : LocaleService.t("chibi.delete_confirm_warn", "Delete this avatar? This cannot be undone.")
                wrapMode: Text.WordWrap
                color: AppearanceService.colOnSurfaceVariant
                font.family: AppearanceService.fontFamily
                font.pixelSize: 11
            }

            GalleryButton {
                Layout.fillWidth: true
                visible: ["castorice", "castoria", "rin-tohsaka", "hiyuki", "kurumi", "sparkle"].some(id => !gallery.avatars.some(a => a.id === id))
                enabled: gallery.connected && !gallery.busy
                text: "Restore built-in avatars"
                glyph: "restore"
                onClicked: gallery.restoreBuiltinsRequested()
            }
        }
    }

    GalleryButton {
        visible: gallery.openPanel === "builder"
        Layout.fillWidth: true
        text: LocaleService.t("chibi.back_to_avatars", "← Avatars")
        onClicked: gallery.openPanel = "library"
    }

    PixelAvatarEditor {
        id: editor
        objectName: "chibi-pixel-editor"
        Layout.fillWidth: true
        visible: gallery.openPanel === "builder"
        saving: gallery.busy || !gallery.connected
        onSaveRequested: (name, pixels) => gallery.saveRequested(name, pixels)
    }
}
