pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Qt.labs.folderlistmodel 2.15
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../services"
import "../visualizer" as VisualizerModule

/**
 * DesktopSurface.qml - Native Quasar Wayland Desktop Surface
 *
 * Implements an integrated desktop surface on WlrLayer.Bottom:
 * - Desktop icon grid for ~/Desktop (files, folders, shortcuts).
 * - Right-click context menu (ПКМ): Create Folder, Create File, Open Terminal, Wallpaper Hub.
 * - Double-click / Enter to launch with xdg-open.
 * - In-place dialog for creating new folders and files.
 * - Never covers tiled or floating application windows.
 */
Scope {
    id: desktopScope

    property string desktopPath: Quickshell.env("HOME") + "/Desktop"

    Process {
        id: execProc
        function run(args) {
            if (running) {
                running = false;
            }
            command = args;
            running = true;
        }
    }

    Variants {
        model: AppearanceService.surfaceScreens

        delegate: PanelWindow {
            id: win

            required property var modelData
            screen: win.modelData

            WlrLayershell.namespace: "quickshell:desktop"
            WlrLayershell.layer: WlrLayer.Bottom
            WlrLayershell.keyboardFocus: (desktopActionModal.visible || itemActionModal.visible)
                ? WlrKeyboardFocus.Exclusive
                : WlrKeyboardFocus.None

            exclusionMode: ExclusionMode.Ignore
            exclusiveZone: 0
            color: "transparent"

            AmbientCanvas {
                anchors.fill: parent
            }

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            property int selectedIndex: -1
            property var contextMenuTarget: null // null = background, object = file
            property var currentDropTarget: null

            // -----------------------------------------------------------------
            // Background Click Interceptor
            // -----------------------------------------------------------------
            MouseArea {
                id: bgMouse
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton

                onClicked: (mouse) => {
                    if (mouse.button === Qt.RightButton) {
                        win.selectedIndex = -1;
                        win.contextMenuTarget = null;
                        contextPopup.openAt(mouse.x, mouse.y);
                    } else {
                        win.selectedIndex = -1;
                        contextPopup.close();
                    }
                    iconCanvas.forceActiveFocus();
                }

                onDoubleClicked: (mouse) => {
                    if (mouse.button === Qt.LeftButton) {
                        win.openDesktopModal(0);
                    }
                }
            }

            // -----------------------------------------------------------------
            // File Model for ~/Desktop
            // -----------------------------------------------------------------
            FolderListModel {
                id: folderModel
                folder: "file://" + desktopScope.desktopPath
                showDirs: true
                showFiles: true
                showHidden: false
                showDotAndDotDot: false
                sortField: FolderListModel.Type
            }

            property var customPositions: ({})

            FileView {
                id: posFile
                path: Quickshell.env("HOME") + "/.config/quickshell/quasar/desktop/positions.json"
                watchChanges: true
                preload: true
                onFileChanged: posFile.reload()
                onTextChanged: win.loadPositions()
                Component.onCompleted: win.loadPositions()
            }

            function loadPositions() {
                try {
                    const txt = posFile.text();
                    if (txt && txt.trim().length > 0) {
                        win.customPositions = JSON.parse(txt);
                    }
                } catch(e) {
                    win.customPositions = {};
                }
            }

            function savePositions() {
                try {
                    posFile.setText(JSON.stringify(win.customPositions, null, 2));
                } catch(e) {}
            }

            function removePosition(fileName) {
                if (win.customPositions && win.customPositions[fileName]) {
                    const nextPositions = Object.assign({}, win.customPositions);
                    delete nextPositions[fileName];
                    win.customPositions = nextPositions;
                    savePositions();
                }
            }

            readonly property int cellW: 104
            readonly property int cellH: 114
            readonly property int gridTopMargin: 48
            readonly property int gridBottomMargin: 80
            readonly property int gridLeftMargin: 24
            readonly property int gridRightMargin: 24

            readonly property int rowsPerCol: Math.max(1, Math.floor((win.height - gridTopMargin - gridBottomMargin) / cellH))
            readonly property int maxCols: Math.max(1, Math.floor((win.width - gridLeftMargin - gridRightMargin) / cellW))

            function getSlotForFile(fileName, index) {
                if (win.customPositions && win.customPositions[fileName]) {
                    const pos = win.customPositions[fileName];
                    if (pos.col !== undefined && pos.row !== undefined) {
                        return { col: pos.col, row: pos.row };
                    }
                }
                const occupied = {};
                for (const k in win.customPositions) {
                    const p = win.customPositions[k];
                    occupied[p.col + "," + p.row] = true;
                }
                let curCol = 0;
                let curRow = 0;
                let foundIndex = 0;
                while (foundIndex <= index) {
                    while (occupied[curCol + "," + curRow]) {
                        curRow++;
                        if (curRow >= win.rowsPerCol) {
                            curRow = 0;
                            curCol++;
                        }
                    }
                    if (foundIndex === index) {
                        return { col: curCol, row: curRow };
                    }
                    occupied[curCol + "," + curRow] = true;
                    foundIndex++;
                    curRow++;
                    if (curRow >= win.rowsPerCol) {
                        curRow = 0;
                        curCol++;
                    }
                }
                return { col: curCol, row: curRow };
            }

            function openItem(index) {
                if (index < 0 || index >= iconRepeater.count) return;
                const item = iconRepeater.itemAt(index);
                if (!item) return;
                if (item.fileIsDir) {
                    Quickshell.execDetached(["dolphin", item.filePath]);
                } else if (item.fileName.toLowerCase().endsWith(".desktop")) {
                    Quickshell.execDetached(["gio", "launch", item.filePath]);
                } else if (item.fileName.toLowerCase().endsWith(".sh")) {
                    Quickshell.execDetached(["bash", item.filePath]);
                } else {
                    Quickshell.execDetached(["xdg-open", item.filePath]);
                }
            }

            function trashItem(index) {
                if (index < 0 || index >= iconRepeater.count) return;
                const item = iconRepeater.itemAt(index);
                if (!item) return;
                win.trashPath(item.filePath);
            }

            function openDesktopModal(tabIndex) {
                desktopActionModal.openModal(tabIndex !== undefined ? tabIndex : 0);
            }

            function openItemModal(target) {
                if (!target) return;
                itemActionModal.openModal(target);
            }

            function duplicatePath(srcPath) {
                if (!srcPath) return;
                const pyScript = "import sys, os, shutil; "
                    + "src = sys.argv[1]; "
                    + "p, f = os.path.split(src); "
                    + "if os.path.isfile(src): "
                    + "    n, ext = os.path.splitext(f); "
                    + "else: "
                    + "    n, ext = f, ''; "
                    + "dst = os.path.join(p, f'{n} (copy){ext}'); "
                    + "c = 1; "
                    + "while os.path.exists(dst): "
                    + "    c += 1; "
                    + "    dst = os.path.join(p, f'{n} (copy {c}){ext}'); "
                    + "if os.path.isdir(src): shutil.copytree(src, dst); "
                    + "else: shutil.copy2(src, dst)";
                Quickshell.execDetached(["python3", "-c", pyScript, srcPath]);
                refreshTimer.restart();
            }

            function renamePath(oldPath, newName) {
                if (!oldPath || !newName || newName.trim().length === 0) return;
                const p = oldPath.lastIndexOf("/");
                const parentDir = p !== -1 ? oldPath.substring(0, p) : desktopScope.desktopPath;
                const newPath = parentDir + "/" + newName.trim();
                if (oldPath === newPath) return;
                Quickshell.execDetached(["mv", oldPath, newPath]);
                win.removePosition(oldPath.split("/").pop());
                refreshTimer.restart();
            }

            function trashPath(targetPath) {
                if (!targetPath) return;
                Quickshell.execDetached(["gio", "trash", targetPath]);
                win.removePosition(targetPath.split("/").pop());
                refreshTimer.restart();
            }

            function formatSize(bytes) {
                if (bytes === undefined || bytes === null || bytes < 0) return "—";
                if (bytes < 1024) return bytes + " B";
                if (bytes < 1024 * 1024) return (bytes / 1024).toFixed(1) + " KB";
                return (bytes / (1024 * 1024)).toFixed(1) + " MB";
            }

            function moveSelection(dCol, dRow) {
                if (iconRepeater.count === 0) return;
                if (win.selectedIndex < 0 || win.selectedIndex >= iconRepeater.count) {
                    win.selectedIndex = 0;
                    return;
                }
                const curItem = iconRepeater.itemAt(win.selectedIndex);
                if (!curItem) {
                    win.selectedIndex = 0;
                    return;
                }
                const curC = curItem.assignedCol;
                const curR = curItem.assignedRow;

                let bestIndex = -1;
                let bestDist = 999999;

                for (let i = 0; i < iconRepeater.count; i++) {
                    if (i === win.selectedIndex) continue;
                    const other = iconRepeater.itemAt(i);
                    if (!other) continue;
                    const oc = other.assignedCol;
                    const or = other.assignedRow;

                    if (dCol > 0 && oc <= curC) continue;
                    if (dCol < 0 && oc >= curC) continue;
                    if (dRow > 0 && or <= curR) continue;
                    if (dRow < 0 && or >= curR) continue;

                    const dist = Math.abs(oc - curC) * 10 + Math.abs(or - curR);
                    if (dist < bestDist) {
                        bestDist = dist;
                        bestIndex = i;
                    }
                }

                if (bestIndex >= 0) {
                    win.selectedIndex = bestIndex;
                } else {
                    if (dRow > 0 || dCol > 0) {
                        win.selectedIndex = (win.selectedIndex + 1) % iconRepeater.count;
                    } else if (dRow < 0 || dCol < 0) {
                        win.selectedIndex = (win.selectedIndex - 1 + iconRepeater.count) % iconRepeater.count;
                    }
                }
            }

            // -----------------------------------------------------------------
            // Desktop Icon Canvas with Drag-and-Drop & Keyboard Navigation
            // -----------------------------------------------------------------
            FocusScope {
                id: iconCanvas
                anchors.fill: parent
                focus: true

                Keys.onTabPressed: (event) => {
                    event.accepted = true;
                    if (iconRepeater.count === 0) return;
                    if (win.selectedIndex < 0) {
                        win.selectedIndex = 0;
                    } else {
                        win.selectedIndex = (win.selectedIndex + 1) % iconRepeater.count;
                    }
                }
                Keys.onBacktabPressed: (event) => {
                    event.accepted = true;
                    if (iconRepeater.count === 0) return;
                    if (win.selectedIndex <= 0) {
                        win.selectedIndex = iconRepeater.count - 1;
                    } else {
                        win.selectedIndex = win.selectedIndex - 1;
                    }
                }
                Keys.onLeftPressed: (event) => {
                    event.accepted = true;
                    win.moveSelection(-1, 0);
                }
                Keys.onRightPressed: (event) => {
                    event.accepted = true;
                    win.moveSelection(1, 0);
                }
                Keys.onUpPressed: (event) => {
                    event.accepted = true;
                    win.moveSelection(0, -1);
                }
                Keys.onDownPressed: (event) => {
                    event.accepted = true;
                    win.moveSelection(0, 1);
                }
                Keys.onReturnPressed: (event) => {
                    event.accepted = true;
                    win.openItem(win.selectedIndex);
                }
                Keys.onEnterPressed: (event) => {
                    event.accepted = true;
                    win.openItem(win.selectedIndex);
                }
                Keys.onDeletePressed: (event) => {
                    event.accepted = true;
                    win.trashItem(win.selectedIndex);
                }

                Repeater {
                    id: iconRepeater
                    model: folderModel

                    delegate: Item {
                        id: itemDelegate
                        required property int index
                        required property string fileName
                        required property string filePath
                        required property url fileUrl
                        required property bool fileIsDir
                        required property var fileSize

                        property bool isDropTarget: false
                        property int assignedCol: 0
                        property int assignedRow: 0

                        function updateSlot() {
                            const slot = win.getSlotForFile(itemDelegate.fileName, itemDelegate.index);
                            assignedCol = slot.col;
                            assignedRow = slot.row;
                            if (!itemDragMouse.drag.active) {
                                itemDelegate.x = win.gridLeftMargin + assignedCol * win.cellW;
                                itemDelegate.y = win.gridTopMargin + assignedRow * win.cellH;
                            }
                        }

                        Component.onCompleted: updateSlot()
                        Connections {
                            target: win
                            function onCustomPositionsChanged() { itemDelegate.updateSlot(); }
                        }

                        width: win.cellW
                        height: win.cellH

                        readonly property bool isSelected: win.selectedIndex === itemDelegate.index

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 4
                            radius: 10
                            color: (win.currentDropTarget === itemDelegate)
                                ? Qt.alpha(AppearanceService.colPrimary || "#7CD9A2", 0.45)
                                : itemDelegate.isSelected
                                    ? Qt.alpha(AppearanceService.colPrimary || "#7CD9A2", 0.28)
                                    : itemDragMouse.containsMouse
                                        ? Qt.alpha(AppearanceService.colOnSurface || "#FFFFFF", 0.12)
                                        : "transparent"
                            border.color: (win.currentDropTarget === itemDelegate)
                                ? (AppearanceService.colPrimary || "#7CD9A2")
                                : itemDelegate.isSelected
                                    ? (AppearanceService.colPrimary || "#7CD9A2")
                                    : "transparent"
                            border.width: 1

                            Behavior on color { ColorAnimation { duration: 120 } }
                            Behavior on border.color { ColorAnimation { duration: 120 } }

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 6
                                spacing: 4

                                FileView {
                                    id: desktopFileView
                                    path: itemDelegate.fileName.toLowerCase().endsWith(".desktop") ? itemDelegate.filePath : ""
                                    preload: true
                                    watchChanges: false
                                }

                                // Icon Resolution
                                Image {
                                    id: iconImg
                                    Layout.alignment: Qt.AlignHCenter
                                    Layout.preferredWidth: 48
                                    Layout.preferredHeight: 48
                                    sourceSize.width: 96
                                    sourceSize.height: 96
                                    fillMode: Image.PreserveAspectFit

                                    source: {
                                        if (itemDelegate.fileIsDir) {
                                            return Quickshell.iconPath("folder") || "image://icon/folder";
                                        }
                                        const lower = itemDelegate.fileName.toLowerCase();
                                        if (lower.endsWith(".png") || lower.endsWith(".jpg") || lower.endsWith(".jpeg") || lower.endsWith(".webp")) {
                                            return itemDelegate.fileUrl;
                                        }
                                        if (lower.indexOf("setting") >= 0) {
                                            return Quickshell.iconPath("preferences-system") || "image://icon/preferences-system";
                                        }
                                        if (lower.endsWith(".desktop")) {
                                            const txt = desktopFileView.text();
                                            if (txt) {
                                                const matchIcon = txt.match(/^Icon\s*=\s*(.+)$/m);
                                                if (matchIcon && matchIcon[1]) {
                                                    const iconPath = matchIcon[1].trim();
                                                    if (iconPath.startsWith("/")) {
                                                        return "file://" + iconPath;
                                                    } else if (iconPath.startsWith("file://")) {
                                                        return iconPath;
                                                    } else {
                                                        return Quickshell.iconPath(iconPath) || "image://icon/" + iconPath;
                                                    }
                                                }
                                            }
                                            return Quickshell.iconPath("application-x-executable") || "image://icon/application-x-executable";
                                        }
                                        if (lower.endsWith(".sh")) {
                                            return Quickshell.iconPath("application-x-shellscript") || "image://icon/application-x-shellscript";
                                        }
                                        if (lower.endsWith(".apk")) {
                                            return Quickshell.iconPath("application-vnd.android.package-archive") || "image://icon/application-vnd.android.package-archive";
                                        }
                                        if (lower.endsWith(".zip") || lower.endsWith(".rar") || lower.endsWith(".7z") || lower.endsWith(".tar.gz")) {
                                            return Quickshell.iconPath("package-x-generic") || "image://icon/package-x-generic";
                                        }
                                        if (lower.endsWith(".txt") || lower.endsWith(".md")) {
                                            return Quickshell.iconPath("text-x-generic") || "image://icon/text-x-generic";
                                        }
                                        return Quickshell.iconPath("unknown") || "image://icon/unknown";
                                    }
                                }

                                // Label with High-Contrast Dropshadow for Any Wallpaper
                                Text {
                                    Layout.fillWidth: true
                                    Layout.alignment: Qt.AlignHCenter
                                    text: {
                                        if (itemDelegate.fileName.toLowerCase().endsWith(".desktop")) {
                                            const txt = desktopFileView.text();
                                            if (txt) {
                                                const matchName = txt.match(/^Name\s*=\s*(.+)$/m);
                                                if (matchName && matchName[1]) {
                                                    return matchName[1].trim();
                                                }
                                            }
                                        }
                                        return itemDelegate.fileName.replace(/\.desktop$/i, "");
                                    }
                                    font.family: AppearanceService.fontFamily
                                    font.pixelSize: 11
                                    font.weight: itemDelegate.isSelected ? Font.DemiBold : Font.Normal
                                    color: "#FFFFFF"
                                    horizontalAlignment: Text.AlignHCenter
                                    elide: Text.ElideRight
                                    maximumLineCount: 2
                                    wrapMode: Text.WrapAnywhere

                                    style: Text.Outline
                                    styleColor: "#E6000000"
                                }
                            }

                            MouseArea {
                                id: itemDragMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton

                                drag.target: itemDelegate
                                drag.axis: Drag.XAndYAxis
                                drag.threshold: 16

                                onPressed: (mouse) => {
                                    win.selectedIndex = itemDelegate.index;
                                    iconCanvas.forceActiveFocus();
                                    itemDelegate.z = 999;
                                }

                                onPositionChanged: (mouse) => {
                                    if (drag.active) {
                                        const cx = itemDelegate.x + itemDelegate.width / 2;
                                        const cy = itemDelegate.y + itemDelegate.height / 2;
                                        let hit = null;
                                        for (let i = 0; i < iconRepeater.count; i++) {
                                            const other = iconRepeater.itemAt(i);
                                            if (other && other !== itemDelegate && other.fileIsDir) {
                                                if (cx >= other.x && cx <= other.x + other.width &&
                                                    cy >= other.y && cy <= other.y + other.height) {
                                                    hit = other;
                                                    break;
                                                }
                                            }
                                        }
                                        win.currentDropTarget = hit;
                                    }
                                }

                                onClicked: (mouse) => {
                                    win.selectedIndex = itemDelegate.index;
                                    iconCanvas.forceActiveFocus();
                                    if (mouse.button === Qt.RightButton) {
                                        contextPopup.close();
                                        itemActionModal.closeModal();
                                        win.openItem(itemDelegate.index);
                                    } else {
                                        contextPopup.close();
                                    }
                                }

                                onDoubleClicked: (mouse) => {
                                    if (mouse.button === Qt.LeftButton) {
                                        contextPopup.close();
                                        win.openItemModal({
                                            name: itemDelegate.fileName,
                                            path: itemDelegate.filePath,
                                            isDir: itemDelegate.fileIsDir,
                                            size: itemDelegate.fileSize,
                                            index: itemDelegate.index
                                        });
                                    }
                                }

                                onReleased: (mouse) => {
                                    itemDelegate.z = 1;
                                    if (drag.active) {
                                        if (win.currentDropTarget && win.currentDropTarget !== itemDelegate) {
                                            const src = itemDelegate.filePath;
                                            const dst = win.currentDropTarget.filePath;
                                            Quickshell.execDetached(["mv", src, dst + "/"]);
                                            win.removePosition(itemDelegate.fileName);
                                            refreshTimer.restart();
                                        } else {
                                            // Dropped on empty desktop area -> calculate grid slot!
                                            const c = Math.max(0, Math.min(win.maxCols - 1, Math.round((itemDelegate.x - win.gridLeftMargin) / win.cellW)));
                                            const r = Math.max(0, Math.min(win.rowsPerCol - 1, Math.round((itemDelegate.y - win.gridTopMargin) / win.cellH)));

                                            const nextPositions = Object.assign({}, win.customPositions);
                                            nextPositions[itemDelegate.fileName] = { col: c, row: r };
                                            win.customPositions = nextPositions;
                                            win.savePositions();
                                            itemDelegate.assignedCol = c;
                                            itemDelegate.assignedRow = r;
                                            itemDelegate.x = win.gridLeftMargin + c * win.cellW;
                                            itemDelegate.y = win.gridTopMargin + r * win.cellH;
                                        }
                                    }
                                    win.currentDropTarget = null;
                                }
                            }
                        }
                    }
                }
            }

            Timer {
                id: refreshTimer
                interval: 350
                repeat: false
                onTriggered: {
                    const f = folderModel.folder;
                    folderModel.folder = "";
                    folderModel.folder = f;
                }
            }

            function getUniqueName(base, ext) {
                const names = [];
                for (let i = 0; i < folderModel.count; i++) {
                    names.push(folderModel.get(i, "fileName"));
                }
                let testName = ext ? (base + ext) : base;
                let counter = 1;
                while (names.indexOf(testName) !== -1) {
                    testName = ext ? (base + " (" + counter + ")" + ext) : (base + " (" + counter + ")");
                    counter++;
                }
                return testName;
            }

            // -----------------------------------------------------------------
            // Native Quasar Context Menu (ПКМ)
            // -----------------------------------------------------------------
            Item {
                id: contextPopup
                visible: false
                z: 9999

                property int targetX: 0
                property int targetY: 0

                function openAt(posX, posY) {
                    targetX = Math.min(posX, win.width - menuPlate.width - 12);
                    targetY = Math.min(posY, win.height - menuPlate.height - 12);
                    visible = true;
                }

                function close() {
                    visible = false;
                }

                Rectangle {
                    id: menuPlate
                    x: contextPopup.targetX
                    y: contextPopup.targetY
                    width: 210
                    height: menuCol.implicitHeight + 16
                    radius: AppearanceService.isLiquidGlass ? 18 : 12
                    color: AppearanceService.isLiquidGlass
                        ? AppearanceService.glassFillDeep
                        : Qt.alpha(AppearanceService.colSurfaceContainer || "#1C241E", 0.94)
                    border.color: AppearanceService.isLiquidGlass
                        ? AppearanceService.glassRim
                        : Qt.alpha(AppearanceService.colPrimary || "#7CD9A2", 0.3)
                    border.width: 1
                    clip: true

                    // Liquid Glass optical sheen
                    Rectangle {
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        height: Math.round(parent.height * 0.45)
                        visible: AppearanceService.isLiquidGlass
                        radius: parent.radius
                        bottomLeftRadius: 0
                        bottomRightRadius: 0
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.16) }
                            GradientStop { position: 1.0; color: "transparent" }
                        }
                    }

                    // Drop shadow effect
                    Rectangle {
                        z: -1
                        anchors.fill: parent
                        anchors.margins: -4
                        radius: 14
                        color: "#30000000"
                    }

                    ColumnLayout {
                        id: menuCol
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 2

                        // ITEM 0: Open (if file/folder)
                        Rectangle {
                            visible: win.contextMenuTarget !== null
                            Layout.fillWidth: true
                            implicitHeight: visible ? 32 : 0
                            radius: 8
                            color: mi0Mouse.containsMouse ? Qt.alpha(AppearanceService.colPrimary, 0.18) : "transparent"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 8

                                Image {
                                    source: Quickshell.iconPath("document-open") || "image://icon/document-open"
                                    Layout.preferredWidth: 16
                                    Layout.preferredHeight: 16
                                    fillMode: Image.PreserveAspectFit
                                }
                                Text {
                                    text: LocaleService.t("desktop.open", "Open")
                                    color: AppearanceService.colOnSurface || "#FFFFFF"
                                    font.family: AppearanceService.fontFamily
                                    font.pixelSize: 12
                                    font.bold: true
                                    Layout.fillWidth: true
                                }
                            }

                            MouseArea {
                                id: mi0Mouse
                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: {
                                    if (win.contextMenuTarget && win.contextMenuTarget.path) {
                                        if (win.contextMenuTarget.isDir) {
                                            Quickshell.execDetached(["dolphin", win.contextMenuTarget.path]);
                                        } else {
                                            Quickshell.execDetached(["xdg-open", win.contextMenuTarget.path]);
                                        }
                                    }
                                    contextPopup.close();
                                }
                            }
                        }

                        // ITEM 0.1: Actions & Details (if file/folder)
                        Rectangle {
                            visible: win.contextMenuTarget !== null
                            Layout.fillWidth: true
                            implicitHeight: visible ? 32 : 0
                            radius: 8
                            color: mi01Mouse.containsMouse ? Qt.alpha(AppearanceService.colPrimary, 0.18) : "transparent"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 8

                                Image {
                                    source: Quickshell.iconPath("preferences-system") || Quickshell.iconPath("dialog-information") || "image://icon/preferences-system"
                                    Layout.preferredWidth: 16
                                    Layout.preferredHeight: 16
                                    fillMode: Image.PreserveAspectFit
                                }
                                Text {
                                    text: LocaleService.t("desktop.item_modal_title", "File & Folder Actions")
                                    color: AppearanceService.colOnSurface || "#FFFFFF"
                                    font.family: AppearanceService.fontFamily
                                    font.pixelSize: 12
                                    Layout.fillWidth: true
                                }
                            }

                            MouseArea {
                                id: mi01Mouse
                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: {
                                    const target = win.contextMenuTarget;
                                    contextPopup.close();
                                    win.openItemModal(target);
                                }
                            }
                        }

                        // ITEM 0.2: Duplicate (if file/folder)
                        Rectangle {
                            visible: win.contextMenuTarget !== null
                            Layout.fillWidth: true
                            implicitHeight: visible ? 32 : 0
                            radius: 8
                            color: mi02Mouse.containsMouse ? Qt.alpha(AppearanceService.colPrimary, 0.18) : "transparent"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 8

                                Image {
                                    source: Quickshell.iconPath("edit-copy") || "image://icon/edit-copy"
                                    Layout.preferredWidth: 16
                                    Layout.preferredHeight: 16
                                    fillMode: Image.PreserveAspectFit
                                }
                                Text {
                                    text: LocaleService.t("desktop.duplicate", "Duplicate")
                                    color: AppearanceService.colOnSurface || "#FFFFFF"
                                    font.family: AppearanceService.fontFamily
                                    font.pixelSize: 12
                                    Layout.fillWidth: true
                                }
                            }

                            MouseArea {
                                id: mi02Mouse
                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: {
                                    if (win.contextMenuTarget && win.contextMenuTarget.path) {
                                        win.duplicatePath(win.contextMenuTarget.path);
                                    }
                                    contextPopup.close();
                                }
                            }
                        }

                        // ITEM 1: New folder (desktop background)
                        Rectangle {
                            visible: win.contextMenuTarget === null
                            Layout.fillWidth: true
                            implicitHeight: visible ? 32 : 0
                            radius: 8
                            color: mi1Mouse.containsMouse ? Qt.alpha(AppearanceService.colPrimary, 0.18) : "transparent"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 8

                                Image {
                                    source: Quickshell.iconPath("folder-new") || Quickshell.iconPath("folder") || "image://icon/folder"
                                    Layout.preferredWidth: 16
                                    Layout.preferredHeight: 16
                                    fillMode: Image.PreserveAspectFit
                                }
                                Text {
                                    text: LocaleService.t("desktop.new_folder", "New Folder")
                                    color: AppearanceService.colOnSurface || "#FFFFFF"
                                    font.family: AppearanceService.fontFamily
                                    font.pixelSize: 12
                                    Layout.fillWidth: true
                                }
                            }

                            MouseArea {
                                id: mi1Mouse
                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: {
                                    contextPopup.close();
                                    win.openDesktopModal(0);
                                }
                            }
                        }

                        // ITEM 2: New file (desktop background)
                        Rectangle {
                            visible: win.contextMenuTarget === null
                            Layout.fillWidth: true
                            implicitHeight: visible ? 32 : 0
                            radius: 8
                            color: mi2Mouse.containsMouse ? Qt.alpha(AppearanceService.colPrimary, 0.18) : "transparent"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 8

                                Image {
                                    source: Quickshell.iconPath("document-new") || Quickshell.iconPath("text-x-generic") || "image://icon/text-x-generic"
                                    Layout.preferredWidth: 16
                                    Layout.preferredHeight: 16
                                    fillMode: Image.PreserveAspectFit
                                }
                                Text {
                                    text: LocaleService.t("desktop.new_file", "New File")
                                    color: AppearanceService.colOnSurface || "#FFFFFF"
                                    font.family: AppearanceService.fontFamily
                                    font.pixelSize: 12
                                    Layout.fillWidth: true
                                }
                            }

                            MouseArea {
                                id: mi2Mouse
                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: {
                                    contextPopup.close();
                                    win.openDesktopModal(1);
                                }
                            }
                        }

                        // Separator
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 1
                            color: Qt.alpha(AppearanceService.colOnSurface || "#FFFFFF", 0.1)
                        }

                        // ITEM 3: Open in terminal
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 32
                            radius: 8
                            color: mi3Mouse.containsMouse ? Qt.alpha(AppearanceService.colPrimary, 0.18) : "transparent"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 8

                                Image {
                                    source: Quickshell.iconPath("utilities-terminal") || "image://icon/utilities-terminal"
                                    Layout.preferredWidth: 16
                                    Layout.preferredHeight: 16
                                    fillMode: Image.PreserveAspectFit
                                }
                                Text {
                                    text: LocaleService.t("desktop.open_terminal", "Open in Terminal")
                                    color: AppearanceService.colOnSurface || "#FFFFFF"
                                    font.family: AppearanceService.fontFamily
                                    font.pixelSize: 12
                                    Layout.fillWidth: true
                                }
                            }

                            MouseArea {
                                id: mi3Mouse
                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: {
                                    const dir = (win.contextMenuTarget && win.contextMenuTarget.isDir)
                                        ? win.contextMenuTarget.path
                                        : desktopScope.desktopPath;
                                    contextPopup.close();
                                    execProc.run(["kitty", "--directory", dir]);
                                }
                            }
                        }

                        // ITEM 4: Change wallpaper (desktop background)
                        Rectangle {
                            visible: win.contextMenuTarget === null
                            Layout.fillWidth: true
                            implicitHeight: visible ? 32 : 0
                            radius: 8
                            color: mi4Mouse.containsMouse ? Qt.alpha(AppearanceService.colPrimary, 0.18) : "transparent"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 8

                                Image {
                                    source: Quickshell.iconPath("preferences-desktop-wallpaper") || "image://icon/preferences-desktop-wallpaper"
                                    Layout.preferredWidth: 16
                                    Layout.preferredHeight: 16
                                    fillMode: Image.PreserveAspectFit
                                }
                                Text {
                                    text: LocaleService.t("desktop.change_wallpaper", "Change Wallpaper")
                                    color: AppearanceService.colOnSurface || "#FFFFFF"
                                    font.family: AppearanceService.fontFamily
                                    font.pixelSize: 12
                                    Layout.fillWidth: true
                                }
                            }

                            MouseArea {
                                id: mi4Mouse
                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: {
                                    contextPopup.close();
                                    execProc.run([(Quickshell.env("HOME") + "/.config/hypr/scripts/wallpaper-picker.sh")]);
                                }
                            }
                        }


                        // ITEM 5: Trash (if file/folder)
                        Rectangle {
                            visible: win.contextMenuTarget !== null
                            Layout.fillWidth: true
                            implicitHeight: visible ? 32 : 0
                            radius: 8
                            color: mi5Mouse.containsMouse ? Qt.alpha("#FF5449", 0.2) : "transparent"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 8

                                Image {
                                    source: Quickshell.iconPath("user-trash") || "image://icon/user-trash"
                                    Layout.preferredWidth: 16
                                    Layout.preferredHeight: 16
                                    fillMode: Image.PreserveAspectFit
                                }
                                Text {
                                    text: LocaleService.t("desktop.trash", "Move to Trash")
                                    color: "#FF897D"
                                    font.family: AppearanceService.fontFamily
                                    font.pixelSize: 12
                                    Layout.fillWidth: true
                                }
                            }

                            MouseArea {
                                id: mi5Mouse
                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: {
                                    if (win.contextMenuTarget && win.contextMenuTarget.path) {
                                        win.trashPath(win.contextMenuTarget.path);
                                    }
                                    contextPopup.close();
                                }
                            }
                        }
                    }
                }
            }

            // -----------------------------------------------------------------
            // Dimmer Backdrop for Modals (клик вне окна закрывает диалог)
            // -----------------------------------------------------------------
            MouseArea {
                id: modalBackdrop
                anchors.fill: parent
                visible: desktopActionModal.visible || itemActionModal.visible
                z: 10000
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton

                Rectangle {
                    anchors.fill: parent
                    color: "#66000000"
                }

                onClicked: {
                    desktopActionModal.closeModal();
                    itemActionModal.closeModal();
                }
            }

            // -----------------------------------------------------------------
            // Desktop Actions Modal (New Folder, New File, Desktop Actions)
            // -----------------------------------------------------------------
            Rectangle {
                id: desktopActionModal
                visible: false
                z: 10001
                anchors.centerIn: parent
                width: 420
                implicitHeight: deskCol.implicitHeight + 36
                radius: 20
                color: Qt.alpha(AppearanceService.colSurfaceContainer || "#171C1A", 0.96)
                border.color: Qt.alpha(AppearanceService.colPrimary || "#7CD9A2", 0.35)
                border.width: 1

                // Outer drop shadow
                Rectangle {
                    z: -1
                    anchors.fill: parent
                    anchors.margins: -6
                    radius: 24
                    color: "#44000000"
                }

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    // Prevent clicks passing through to desktop
                }

                property int activeTab: 0 // 0: New Folder, 1: New File

                function openModal(tabIndex) {
                    activeTab = (tabIndex === 1) ? 1 : 0;
                    if (activeTab === 0) {
                        deskFolderInput.text = win.getUniqueName(LocaleService.t("desktop.default_folder_name", "New Folder"), "");
                        visible = true;
                        deskFolderInput.forceActiveFocus();
                        deskFolderInput.selectAll();
                    } else {
                        deskFileInput.text = win.getUniqueName(LocaleService.t("desktop.default_file_name", "New_Document"), ".txt");
                        visible = true;
                        deskFileInput.forceActiveFocus();
                        deskFileInput.selectAll();
                    }
                }

                function closeModal() {
                    visible = false;
                }

                function createFolder() {
                    const name = deskFolderInput.text.trim();
                    if (name.length > 0) {
                        Quickshell.execDetached(["mkdir", "-p", desktopScope.desktopPath + "/" + name]);
                        refreshTimer.restart();
                    }
                    closeModal();
                }

                function createFile() {
                    const name = deskFileInput.text.trim();
                    if (name.length > 0) {
                        Quickshell.execDetached(["touch", desktopScope.desktopPath + "/" + name]);
                        refreshTimer.restart();
                    }
                    closeModal();
                }

                ColumnLayout {
                    id: deskCol
                    anchors.fill: parent
                    anchors.margins: 18
                    spacing: 14

                    // Modal Header
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10

                        Image {
                            source: Quickshell.iconPath("user-desktop") || Quickshell.iconPath("preferences-desktop-wallpaper") || "image://icon/user-desktop"
                            Layout.preferredWidth: 20
                            Layout.preferredHeight: 20
                            fillMode: Image.PreserveAspectFit
                        }

                        Text {
                            text: LocaleService.t("desktop.modal_desktop_title", "Desktop")
                            color: AppearanceService.colOnSurface || "#FFFFFF"
                            font.family: AppearanceService.fontFamily
                            font.pixelSize: 15
                            font.bold: true
                            Layout.fillWidth: true
                        }

                        // Close button '✕'
                        Rectangle {
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 28
                            radius: 14
                            color: deskCloseMouse.containsMouse ? Qt.alpha(AppearanceService.colOnSurface || "#FFFFFF", 0.12) : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: "✕"
                                font.pixelSize: 12
                                color: deskCloseMouse.containsMouse ? (AppearanceService.colOnSurface || "#FFFFFF") : (AppearanceService.colOnSurfaceVariant || "#BFC9C2")
                            }

                            MouseArea {
                                id: deskCloseMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: desktopActionModal.closeModal()
                            }
                        }
                    }

                    // Segmented Tab Switcher (Folder, File, Actions)
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 38
                        radius: 14
                        color: Qt.alpha(AppearanceService.colSurfaceContainerHighest || "#2C322F", 0.55)
                        border.color: Qt.alpha(AppearanceService.colOutlineVariant || "#404944", 0.4)
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 3
                            spacing: 4

                            // Tab 0: New Folder
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 11
                                color: desktopActionModal.activeTab === 0
                                    ? (AppearanceService.colPrimary || "#7CD9A2")
                                    : t0Mouse.containsMouse
                                        ? Qt.alpha(AppearanceService.colOnSurface || "#FFFFFF", 0.08)
                                        : "transparent"

                                Text {
                                    anchors.centerIn: parent
                                    text: "📁 " + LocaleService.t("desktop.tab_new_folder", "New Folder")
                                    font.family: AppearanceService.fontFamily
                                    font.pixelSize: 12
                                    font.weight: desktopActionModal.activeTab === 0 ? Font.DemiBold : Font.Normal
                                    color: desktopActionModal.activeTab === 0
                                        ? (AppearanceService.colOnPrimary || "#003822")
                                        : (AppearanceService.colOnSurface || "#FFFFFF")
                                }

                                MouseArea {
                                    id: t0Mouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: {
                                        desktopActionModal.activeTab = 0;
                                        deskFolderInput.forceActiveFocus();
                                        deskFolderInput.selectAll();
                                    }
                                }
                            }

                            // Tab 1: New File
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 11
                                color: desktopActionModal.activeTab === 1
                                    ? (AppearanceService.colPrimary || "#7CD9A2")
                                    : t1Mouse.containsMouse
                                        ? Qt.alpha(AppearanceService.colOnSurface || "#FFFFFF", 0.08)
                                        : "transparent"

                                Text {
                                    anchors.centerIn: parent
                                    text: "📄 " + LocaleService.t("desktop.tab_new_file", "New File")
                                    font.family: AppearanceService.fontFamily
                                    font.pixelSize: 12
                                    font.weight: desktopActionModal.activeTab === 1 ? Font.DemiBold : Font.Normal
                                    color: desktopActionModal.activeTab === 1
                                        ? (AppearanceService.colOnPrimary || "#003822")
                                        : (AppearanceService.colOnSurface || "#FFFFFF")
                                }

                                MouseArea {
                                    id: t1Mouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: {
                                        desktopActionModal.activeTab = 1;
                                        deskFileInput.forceActiveFocus();
                                        deskFileInput.selectAll();
                                    }
                                }
                            }

                        }
                    }

                    // Content View for Tab 0: New Folder
                    ColumnLayout {
                        visible: desktopActionModal.activeTab === 0
                        Layout.fillWidth: true
                        spacing: 12

                        Text {
                            text: LocaleService.t("desktop.folder_name_label", "Folder Name")
                            font.family: AppearanceService.fontFamily
                            font.pixelSize: 12
                            color: AppearanceService.colOnSurfaceVariant || "#BFC9C2"
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 40
                            radius: 12
                            color: Qt.alpha(AppearanceService.colSurfaceContainerHighest || "#2C322F", 0.6)
                            border.color: deskFolderInput.activeFocus ? (AppearanceService.colPrimary || "#7CD9A2") : Qt.alpha(AppearanceService.colOutlineVariant || "#404944", 0.5)
                            border.width: 1

                            TextField {
                                id: deskFolderInput
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                color: AppearanceService.colOnSurface || "#FFFFFF"
                                font.family: AppearanceService.fontFamily
                                font.pixelSize: 13
                                background: null
                                onAccepted: desktopActionModal.createFolder()
                                Keys.onEscapePressed: desktopActionModal.closeModal()
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.topMargin: 4
                            spacing: 10

                            Item { Layout.fillWidth: true }

                            // Cancel Button
                            Rectangle {
                                implicitWidth: 90
                                implicitHeight: 36
                                radius: 12
                                color: can0Mouse.containsMouse ? Qt.alpha(AppearanceService.colOnSurface || "#FFFFFF", 0.12) : Qt.alpha(AppearanceService.colOnSurface || "#FFFFFF", 0.06)
                                border.color: Qt.alpha(AppearanceService.colOutlineVariant || "#404944", 0.4)
                                border.width: 1

                                Text {
                                    anchors.centerIn: parent
                                    text: LocaleService.t("desktop.cancel", "Cancel")
                                    font.family: AppearanceService.fontFamily
                                    font.pixelSize: 13
                                    color: AppearanceService.colOnSurface || "#FFFFFF"
                                }

                                MouseArea {
                                    id: can0Mouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: desktopActionModal.closeModal()
                                }
                            }

                            // Create Button (High Contrast!)
                            Rectangle {
                                implicitWidth: 100
                                implicitHeight: 36
                                radius: 12
                                color: cre0Mouse.containsMouse
                                    ? Qt.lighter(AppearanceService.colPrimary || "#7CD9A2", 1.1)
                                    : (AppearanceService.colPrimary || "#7CD9A2")

                                Text {
                                    anchors.centerIn: parent
                                    text: LocaleService.t("desktop.create", "Create")
                                    font.family: AppearanceService.fontFamily
                                    font.pixelSize: 13
                                    font.bold: true
                                    color: AppearanceService.colOnPrimary || "#003822"
                                }

                                MouseArea {
                                    id: cre0Mouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: desktopActionModal.createFolder()
                                }
                            }
                        }
                    }

                    // Content View for Tab 1: New File
                    ColumnLayout {
                        visible: desktopActionModal.activeTab === 1
                        Layout.fillWidth: true
                        spacing: 12

                        Text {
                            text: LocaleService.t("desktop.file_name_label", "File Name")
                            font.family: AppearanceService.fontFamily
                            font.pixelSize: 12
                            color: AppearanceService.colOnSurfaceVariant || "#BFC9C2"
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 40
                            radius: 12
                            color: Qt.alpha(AppearanceService.colSurfaceContainerHighest || "#2C322F", 0.6)
                            border.color: deskFileInput.activeFocus ? (AppearanceService.colPrimary || "#7CD9A2") : Qt.alpha(AppearanceService.colOutlineVariant || "#404944", 0.5)
                            border.width: 1

                            TextField {
                                id: deskFileInput
                                anchors.fill: parent
                                anchors.leftMargin: 12
                                anchors.rightMargin: 12
                                color: AppearanceService.colOnSurface || "#FFFFFF"
                                font.family: AppearanceService.fontFamily
                                font.pixelSize: 13
                                background: null
                                onAccepted: desktopActionModal.createFile()
                                Keys.onEscapePressed: desktopActionModal.closeModal()
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.topMargin: 4
                            spacing: 10

                            Item { Layout.fillWidth: true }

                            // Cancel Button
                            Rectangle {
                                implicitWidth: 90
                                implicitHeight: 36
                                radius: 12
                                color: can1Mouse.containsMouse ? Qt.alpha(AppearanceService.colOnSurface || "#FFFFFF", 0.12) : Qt.alpha(AppearanceService.colOnSurface || "#FFFFFF", 0.06)
                                border.color: Qt.alpha(AppearanceService.colOutlineVariant || "#404944", 0.4)
                                border.width: 1

                                Text {
                                    anchors.centerIn: parent
                                    text: LocaleService.t("desktop.cancel", "Cancel")
                                    font.family: AppearanceService.fontFamily
                                    font.pixelSize: 13
                                    color: AppearanceService.colOnSurface || "#FFFFFF"
                                }

                                MouseArea {
                                    id: can1Mouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: desktopActionModal.closeModal()
                                }
                            }

                            // Create Button (High Contrast!)
                            Rectangle {
                                implicitWidth: 100
                                implicitHeight: 36
                                radius: 12
                                color: cre1Mouse.containsMouse
                                    ? Qt.lighter(AppearanceService.colPrimary || "#7CD9A2", 1.1)
                                    : (AppearanceService.colPrimary || "#7CD9A2")

                                Text {
                                    anchors.centerIn: parent
                                    text: LocaleService.t("desktop.create", "Create")
                                    font.family: AppearanceService.fontFamily
                                    font.pixelSize: 13
                                    font.bold: true
                                    color: AppearanceService.colOnPrimary || "#003822"
                                }

                                MouseArea {
                                    id: cre1Mouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: desktopActionModal.createFile()
                                }
                            }
                        }
                    }

                }
            }

            // -----------------------------------------------------------------
            // Item Action Modal (Rename, Delete, Duplicate, Details)
            // -----------------------------------------------------------------
            Rectangle {
                id: itemActionModal
                visible: false
                z: 10001
                anchors.centerIn: parent
                width: 440
                implicitHeight: itemCol.implicitHeight + 36
                radius: 20
                color: Qt.alpha(AppearanceService.colSurfaceContainer || "#171C1A", 0.96)
                border.color: Qt.alpha(AppearanceService.colPrimary || "#7CD9A2", 0.35)
                border.width: 1

                // Outer drop shadow
                Rectangle {
                    z: -1
                    anchors.fill: parent
                    anchors.margins: -6
                    radius: 24
                    color: "#44000000"
                }

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    // Prevent clicks passing through
                }

                property var currentTarget: null
                property int activeTab: 0 // 0: Manage, 1: Details

                function openModal(target) {
                    if (!target) return;
                    currentTarget = target;
                    activeTab = 0;
                    itemRenameInput.text = target.name || "";
                    visible = true;
                    itemRenameInput.forceActiveFocus();
                    itemRenameInput.selectAll();
                }

                function closeModal() {
                    visible = false;
                    currentTarget = null;
                }

                function doRename() {
                    if (!currentTarget || !currentTarget.path) return;
                    const newName = itemRenameInput.text.trim();
                    if (newName.length > 0 && newName !== currentTarget.name) {
                        win.renamePath(currentTarget.path, newName);
                    }
                    closeModal();
                }

                function resolveIcon(target) {
                    if (!target) return "";
                    if (target.isDir) {
                        return Quickshell.iconPath("folder") || "image://icon/folder";
                    }
                    const lower = (target.name || "").toLowerCase();
                    if (lower.endsWith(".png") || lower.endsWith(".jpg") || lower.endsWith(".jpeg") || lower.endsWith(".webp")) {
                        return "file://" + target.path;
                    }
                    if (lower.endsWith(".desktop")) {
                        return Quickshell.iconPath("application-x-executable") || "image://icon/application-x-executable";
                    }
                    if (lower.endsWith(".sh")) {
                        return Quickshell.iconPath("application-x-shellscript") || "image://icon/application-x-shellscript";
                    }
                    if (lower.endsWith(".apk")) {
                        return Quickshell.iconPath("application-vnd.android.package-archive") || "image://icon/application-vnd.android.package-archive";
                    }
                    if (lower.endsWith(".zip") || lower.endsWith(".rar") || lower.endsWith(".7z") || lower.endsWith(".tar.gz")) {
                        return Quickshell.iconPath("package-x-generic") || "image://icon/package-x-generic";
                    }
                    return Quickshell.iconPath("text-x-generic") || "image://icon/text-x-generic";
                }

                function resolveType(target) {
                    if (!target) return "";
                    if (target.isDir) return LocaleService.t("desktop.type_folder", "Folder");
                    const lower = (target.name || "").toLowerCase();
                    if (lower.endsWith(".desktop")) return LocaleService.t("desktop.type_desktop", "App Shortcut");
                    if (lower.endsWith(".sh")) return LocaleService.t("desktop.type_script", "Shell Script");
                    return LocaleService.t("desktop.type_file", "File");
                }

                ColumnLayout {
                    id: itemCol
                    anchors.fill: parent
                    anchors.margins: 18
                    spacing: 14

                    // Modal Header with Name and Close button
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            Text {
                                text: itemActionModal.currentTarget ? itemActionModal.currentTarget.name : ""
                                color: AppearanceService.colOnSurface || "#FFFFFF"
                                font.family: AppearanceService.fontFamily
                                font.pixelSize: 15
                                font.bold: true
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            Text {
                                text: itemActionModal.resolveType(itemActionModal.currentTarget)
                                color: AppearanceService.colOnSurfaceVariant || "#BFC9C2"
                                font.family: AppearanceService.fontFamily
                                font.pixelSize: 12
                            }
                        }

                        // Close button '✕'
                        Rectangle {
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 28
                            radius: 14
                            color: itemCloseMouse.containsMouse ? Qt.alpha(AppearanceService.colOnSurface || "#FFFFFF", 0.12) : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: "✕"
                                font.pixelSize: 12
                                color: itemCloseMouse.containsMouse ? (AppearanceService.colOnSurface || "#FFFFFF") : (AppearanceService.colOnSurfaceVariant || "#BFC9C2")
                            }

                            MouseArea {
                                id: itemCloseMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: itemActionModal.closeModal()
                            }
                        }
                    }

                    // Segmented Tab Switcher (Manage, Details)
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 38
                        radius: 14
                        color: Qt.alpha(AppearanceService.colSurfaceContainerHighest || "#2C322F", 0.55)
                        border.color: Qt.alpha(AppearanceService.colOutlineVariant || "#404944", 0.4)
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.margins: 3
                            spacing: 4

                            // Tab 0: Manage
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 11
                                color: itemActionModal.activeTab === 0
                                    ? (AppearanceService.colPrimary || "#7CD9A2")
                                    : it0Mouse.containsMouse
                                        ? Qt.alpha(AppearanceService.colOnSurface || "#FFFFFF", 0.08)
                                        : "transparent"

                                Text {
                                    anchors.centerIn: parent
                                    text: LocaleService.t("desktop.item_tab_manage", "Manage")
                                    font.family: AppearanceService.fontFamily
                                    font.pixelSize: 12
                                    font.weight: itemActionModal.activeTab === 0 ? Font.DemiBold : Font.Normal
                                    color: itemActionModal.activeTab === 0
                                        ? (AppearanceService.colOnPrimary || "#003822")
                                        : (AppearanceService.colOnSurface || "#FFFFFF")
                                }

                                MouseArea {
                                    id: it0Mouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: {
                                        itemActionModal.activeTab = 0;
                                        itemRenameInput.forceActiveFocus();
                                    }
                                }
                            }

                            // Tab 1: Details
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                radius: 11
                                color: itemActionModal.activeTab === 1
                                    ? (AppearanceService.colPrimary || "#7CD9A2")
                                    : it1Mouse.containsMouse
                                        ? Qt.alpha(AppearanceService.colOnSurface || "#FFFFFF", 0.08)
                                        : "transparent"

                                Text {
                                    anchors.centerIn: parent
                                    text: LocaleService.t("desktop.item_tab_details", "Details")
                                    font.family: AppearanceService.fontFamily
                                    font.pixelSize: 12
                                    font.weight: itemActionModal.activeTab === 1 ? Font.DemiBold : Font.Normal
                                    color: itemActionModal.activeTab === 1
                                        ? (AppearanceService.colOnPrimary || "#003822")
                                        : (AppearanceService.colOnSurface || "#FFFFFF")
                                }

                                MouseArea {
                                    id: it1Mouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: {
                                        itemActionModal.activeTab = 1;
                                    }
                                }
                            }
                        }
                    }

                    // Content View for Tab 0: Manage (Rename + Actions)
                    ColumnLayout {
                        visible: itemActionModal.activeTab === 0
                        Layout.fillWidth: true
                        spacing: 12

                        // Rename Section
                        Text {
                            text: LocaleService.t("desktop.rename_file", "Rename")
                            font.family: AppearanceService.fontFamily
                            font.pixelSize: 12
                            color: AppearanceService.colOnSurfaceVariant || "#BFC9C2"
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 38
                                radius: 12
                                color: Qt.alpha(AppearanceService.colSurfaceContainerHighest || "#2C322F", 0.6)
                                border.color: itemRenameInput.activeFocus ? (AppearanceService.colPrimary || "#7CD9A2") : Qt.alpha(AppearanceService.colOutlineVariant || "#404944", 0.5)
                                border.width: 1

                                TextField {
                                    id: itemRenameInput
                                    anchors.fill: parent
                                    anchors.leftMargin: 12
                                    anchors.rightMargin: 12
                                    color: AppearanceService.colOnSurface || "#FFFFFF"
                                    font.family: AppearanceService.fontFamily
                                    font.pixelSize: 13
                                    background: null
                                    placeholderText: LocaleService.t("desktop.rename_placeholder", "Enter name…")
                                    placeholderTextColor: Qt.alpha(AppearanceService.colOnSurfaceVariant || "#BFC9C2", 0.5)
                                    onAccepted: itemActionModal.doRename()
                                    Keys.onEscapePressed: itemActionModal.closeModal()
                                }
                            }

                            // Rename Button
                            Rectangle {
                                implicitWidth: 88
                                implicitHeight: 38
                                radius: 12
                                color: renBtnMouse.containsMouse
                                    ? Qt.lighter(AppearanceService.colPrimary || "#7CD9A2", 1.1)
                                    : (AppearanceService.colPrimary || "#7CD9A2")

                                Text {
                                    anchors.centerIn: parent
                                    text: LocaleService.t("desktop.rename", "Rename")
                                    font.family: AppearanceService.fontFamily
                                    font.pixelSize: 13
                                    font.bold: true
                                    color: AppearanceService.colOnPrimary || "#003822"
                                }

                                MouseArea {
                                    id: renBtnMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: itemActionModal.doRename()
                                }
                            }
                        }

                        // Quick Actions Grid (2 columns: Open, Duplicate, Terminal, Trash)
                        GridLayout {
                            Layout.fillWidth: true
                            columns: 2
                            rowSpacing: 8
                            columnSpacing: 8

                            // Action 1: Open
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 40
                                radius: 12
                                color: actOpenMouse.containsMouse ? Qt.alpha(AppearanceService.colPrimary || "#7CD9A2", 0.16) : Qt.alpha(AppearanceService.colSurfaceContainerHighest || "#2C322F", 0.5)
                                border.color: actOpenMouse.containsMouse ? (AppearanceService.colPrimary || "#7CD9A2") : "transparent"
                                border.width: 1

                                Text {
                                    anchors.centerIn: parent
                                    text: LocaleService.t("desktop.open_file", "Open")
                                    color: AppearanceService.colOnSurface || "#FFFFFF"
                                    font.family: AppearanceService.fontFamily
                                    font.pixelSize: 12
                                    font.bold: true
                                }

                                MouseArea {
                                    id: actOpenMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: {
                                        if (itemActionModal.currentTarget && itemActionModal.currentTarget.path) {
                                            if (itemActionModal.currentTarget.isDir) {
                                                Quickshell.execDetached(["dolphin", itemActionModal.currentTarget.path]);
                                            } else {
                                                Quickshell.execDetached(["xdg-open", itemActionModal.currentTarget.path]);
                                            }
                                        }
                                        itemActionModal.closeModal();
                                    }
                                }
                            }

                            // Action 2: Duplicate
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 40
                                radius: 12
                                color: actDupMouse.containsMouse ? Qt.alpha(AppearanceService.colPrimary || "#7CD9A2", 0.16) : Qt.alpha(AppearanceService.colSurfaceContainerHighest || "#2C322F", 0.5)
                                border.color: actDupMouse.containsMouse ? (AppearanceService.colPrimary || "#7CD9A2") : "transparent"
                                border.width: 1

                                Text {
                                    anchors.centerIn: parent
                                    text: LocaleService.t("desktop.duplicate", "Duplicate")
                                    color: AppearanceService.colOnSurface || "#FFFFFF"
                                    font.family: AppearanceService.fontFamily
                                    font.pixelSize: 12
                                    font.bold: true
                                }

                                MouseArea {
                                    id: actDupMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: {
                                        if (itemActionModal.currentTarget && itemActionModal.currentTarget.path) {
                                            win.duplicatePath(itemActionModal.currentTarget.path);
                                        }
                                        itemActionModal.closeModal();
                                    }
                                }
                            }

                            // Action 3: Open in Terminal
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 40
                                radius: 12
                                color: actTermMouse.containsMouse ? Qt.alpha(AppearanceService.colPrimary || "#7CD9A2", 0.16) : Qt.alpha(AppearanceService.colSurfaceContainerHighest || "#2C322F", 0.5)
                                border.color: actTermMouse.containsMouse ? (AppearanceService.colPrimary || "#7CD9A2") : "transparent"
                                border.width: 1

                                Text {
                                    anchors.centerIn: parent
                                    text: LocaleService.t("desktop.open_terminal", "Open in Terminal")
                                    color: AppearanceService.colOnSurface || "#FFFFFF"
                                    font.family: AppearanceService.fontFamily
                                    font.pixelSize: 12
                                    font.bold: true
                                }

                                MouseArea {
                                    id: actTermMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: {
                                        if (itemActionModal.currentTarget && itemActionModal.currentTarget.path) {
                                            const dir = itemActionModal.currentTarget.isDir
                                                ? itemActionModal.currentTarget.path
                                                : desktopScope.desktopPath;
                                            Quickshell.execDetached(["kitty", "--directory", dir]);
                                        }
                                        itemActionModal.closeModal();
                                    }
                                }
                            }

                            // Action 4: Move to Trash (Danger Accent)
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 40
                                radius: 12
                                color: actTrashMouse.containsMouse ? Qt.alpha("#FF5449", 0.28) : Qt.alpha("#FF5449", 0.12)
                                border.color: Qt.alpha("#FF5449", 0.45)
                                border.width: 1

                                Text {
                                    anchors.centerIn: parent
                                    text: LocaleService.t("desktop.trash", "Move to Trash")
                                    color: "#FF897D"
                                    font.family: AppearanceService.fontFamily
                                    font.pixelSize: 12
                                    font.bold: true
                                }

                                MouseArea {
                                    id: actTrashMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: {
                                        if (itemActionModal.currentTarget && itemActionModal.currentTarget.path) {
                                            win.trashPath(itemActionModal.currentTarget.path);
                                        }
                                        itemActionModal.closeModal();
                                    }
                                }
                            }
                        }
                    }

                    // Content View for Tab 1: Details
                    ColumnLayout {
                        visible: itemActionModal.activeTab === 1
                        Layout.fillWidth: true
                        spacing: 10

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: detailsCol.implicitHeight + 20
                            radius: 14
                            color: Qt.alpha(AppearanceService.colSurfaceContainerHighest || "#2C322F", 0.45)
                            border.color: Qt.alpha(AppearanceService.colOutlineVariant || "#404944", 0.3)
                            border.width: 1

                            ColumnLayout {
                                id: detailsCol
                                anchors.fill: parent
                                anchors.margins: 12
                                spacing: 8

                                // Name Row
                                RowLayout {
                                    Layout.fillWidth: true
                                    Text {
                                        text: LocaleService.t("desktop.info_name", "Name") + ":"
                                        color: AppearanceService.colOnSurfaceVariant || "#BFC9C2"
                                        font.family: AppearanceService.fontFamily
                                        font.pixelSize: 12
                                        Layout.preferredWidth: 60
                                    }
                                    Text {
                                        text: itemActionModal.currentTarget ? itemActionModal.currentTarget.name : ""
                                        color: AppearanceService.colOnSurface || "#FFFFFF"
                                        font.family: AppearanceService.fontFamily
                                        font.pixelSize: 12
                                        font.bold: true
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }
                                }

                                // Type Row
                                RowLayout {
                                    Layout.fillWidth: true
                                    Text {
                                        text: LocaleService.t("desktop.info_type", "Type") + ":"
                                        color: AppearanceService.colOnSurfaceVariant || "#BFC9C2"
                                        font.family: AppearanceService.fontFamily
                                        font.pixelSize: 12
                                        Layout.preferredWidth: 60
                                    }
                                    Text {
                                        text: itemActionModal.resolveType(itemActionModal.currentTarget)
                                        color: AppearanceService.colOnSurface || "#FFFFFF"
                                        font.family: AppearanceService.fontFamily
                                        font.pixelSize: 12
                                        Layout.fillWidth: true
                                    }
                                }

                                // Size Row
                                RowLayout {
                                    Layout.fillWidth: true
                                    Text {
                                        text: LocaleService.t("desktop.info_size", "Size") + ":"
                                        color: AppearanceService.colOnSurfaceVariant || "#BFC9C2"
                                        font.family: AppearanceService.fontFamily
                                        font.pixelSize: 12
                                        Layout.preferredWidth: 60
                                    }
                                    Text {
                                        text: (itemActionModal.currentTarget && itemActionModal.currentTarget.isDir)
                                            ? "—"
                                            : win.formatSize(itemActionModal.currentTarget ? itemActionModal.currentTarget.size : 0)
                                        color: AppearanceService.colOnSurface || "#FFFFFF"
                                        font.family: AppearanceService.fontFamily
                                        font.pixelSize: 12
                                        Layout.fillWidth: true
                                    }
                                }

                                // Path Row
                                RowLayout {
                                    Layout.fillWidth: true
                                    Text {
                                        text: LocaleService.t("desktop.info_path", "Path") + ":"
                                        color: AppearanceService.colOnSurfaceVariant || "#BFC9C2"
                                        font.family: AppearanceService.fontFamily
                                        font.pixelSize: 12
                                        Layout.preferredWidth: 60
                                    }
                                    Text {
                                        text: itemActionModal.currentTarget ? itemActionModal.currentTarget.path : ""
                                        color: AppearanceService.colOnSurface || "#FFFFFF"
                                        font.family: AppearanceService.fontFamily
                                        font.pixelSize: 11
                                        elide: Text.ElideMiddle
                                        Layout.fillWidth: true
                                    }
                                }
                            }
                        }

                        // Open in Dolphin Button
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 38
                            radius: 12
                            color: dolBtnMouse.containsMouse ? Qt.alpha(AppearanceService.colPrimary || "#7CD9A2", 0.16) : Qt.alpha(AppearanceService.colSurfaceContainerHighest || "#2C322F", 0.5)
                            border.color: dolBtnMouse.containsMouse ? (AppearanceService.colPrimary || "#7CD9A2") : "transparent"
                            border.width: 1

                            Text {
                                anchors.centerIn: parent
                                text: LocaleService.t("desktop.open_dolphin", "File Manager")
                                color: AppearanceService.colOnSurface || "#FFFFFF"
                                font.family: AppearanceService.fontFamily
                                font.pixelSize: 12
                                font.bold: true
                            }

                            MouseArea {
                                id: dolBtnMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: {
                                    if (itemActionModal.currentTarget && itemActionModal.currentTarget.path) {
                                        Quickshell.execDetached(["dolphin", "--select", itemActionModal.currentTarget.path]);
                                    }
                                    itemActionModal.closeModal();
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
