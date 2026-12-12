pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../services"
import "../widgets" as Widgets

/**
 * ScreenshotToast.qml — Clean, Minimalist Material Design 3 Screenshot Toast
 *
 * Strict Reference Spec:
 *  1. Header: No icon. Bold title ("Screenshot Captured" / "Screenshot Saved") + muted subtitle ("Copied to clipboard" / filename).
 *  2. Actions: Save (secondary / outlined) on LEFT, Edit (primary / filled accent) on RIGHT.
 *  3. Card Geometry: 16px soft corner radius, borderless (border.width: 0), deep soft drop shadow.
 *  4. Monolithic Progress Rail: 2px hairline countdown track directly locked across the full bottom edge of the card.
 *  5. Widescreen Thumbnail: 96×60px (16:10) with subtle hover scrim and quick-open Satty launcher.
 */
Scope {
    id: scopeRoot

    // ───────────────────────── Public API ─────────────────────────
    property var screenshotManager: ScreenshotManager
    property bool toastActive: false
    property string tempPath: ""
    property double autoDismissDuration: 4500
    property bool isHovered: false
    property bool wasSaved: false

    // ────────────────────── Internal presentation state ──────────────────────
    property bool closing: false
    property real dismissProgress: 1.0
    property string savedPath: ""

    readonly property int cardWidth: 310
    readonly property bool cardVisible: scopeRoot.toastActive && !scopeRoot.closing

    readonly property string displayFileName: {
        const source = scopeRoot.savedPath.length > 0 ? scopeRoot.savedPath : scopeRoot.tempPath;
        if (source.length === 0) return "";
        const parts = source.split("/");
        return parts[parts.length - 1];
    }

    readonly property var focusedScreen: Quickshell.screens.find(
        s => s.name === Hyprland.focusedMonitor?.name
    ) ?? Quickshell.screens[0]

    // ────────────────────────────── Lifecycle ───────────────────────────────
    function show(path) {
        closeTimer.stop();
        scopeRoot.closing = false;
        scopeRoot.tempPath = path;
        scopeRoot.savedPath = "";
        scopeRoot.wasSaved = false;
        scopeRoot.isHovered = false;
        scopeRoot.toastActive = true;

        scopeRoot.dismissProgress = 1.0;
        countdownAnim.restart();
    }

    function dismiss() {
        if (!scopeRoot.toastActive || scopeRoot.closing)
            return;

        countdownAnim.stop();
        scopeRoot.closing = true;
        closeTimer.restart();
    }

    function finalizeDismiss() {
        scopeRoot.closing = false;
        scopeRoot.toastActive = false;
        scopeRoot.tempPath = "";
        scopeRoot.savedPath = "";
        scopeRoot.wasSaved = false;
        scopeRoot.isHovered = false;

        if (scopeRoot.screenshotManager && scopeRoot.screenshotManager.state === "prompting") {
            scopeRoot.screenshotManager.dismissPrompt();
        }
    }

    function extendCountdown() {
        if (!scopeRoot.toastActive || scopeRoot.closing)
            return;
        scopeRoot.dismissProgress = 1.0;
        countdownAnim.restart();
        if (scopeRoot.isHovered)
            countdownAnim.pause();
    }

    function openEditor(andDismiss) {
        if (scopeRoot.screenshotManager)
            scopeRoot.screenshotManager.editInSatty(scopeRoot.tempPath);
        if (andDismiss)
            scopeRoot.dismiss();
    }

    function runOcr() {
        if (!scopeRoot.tempPath) return;
        const p = scopeRoot.tempPath;
        Quickshell.execDetached([
            (Quickshell.env("HOME") + "/.local/bin/quasar-do-ocr"), p
        ]);
        scopeRoot.dismiss();
    }

    function saveToDisk() {
        if (scopeRoot.screenshotManager && !scopeRoot.wasSaved) {
            scopeRoot.screenshotManager.saveScreenshot();
            scopeRoot.wasSaved = true;
            scopeRoot.extendCountdown();
        }
    }

    Connections {
        target: scopeRoot.screenshotManager

        function onScreenshotSaved(finalPath) {
            scopeRoot.savedPath = finalPath;
            scopeRoot.wasSaved = true;
            scopeRoot.extendCountdown();
        }

        function onPromptDismissed() {
            scopeRoot.dismiss();
        }
    }

    // ═══════════════════════════════ Overlay ════════════════════════════════
    PanelWindow {
        id: toastWindow

        visible: scopeRoot.toastActive
        screen: scopeRoot.focusedScreen

        Connections {
            target: scopeRoot
            function onFocusedScreenChanged() {
                toastWindow.screen = scopeRoot.focusedScreen;
            }
        }

        WlrLayershell.namespace: "quickshell:screenshotToast"
        WlrLayershell.layer: WlrLayer.Overlay
        exclusionMode: ExclusionMode.Ignore
        exclusiveZone: 0

        anchors {
            top: true
            right: true
        }

        margins {
            top: 34
            right: 12
        }

        color: "transparent"
        implicitWidth: scopeRoot.cardWidth + 24
        implicitHeight: 160

        mask: Region {
            item: card
        }

        Timer {
            id: closeTimer
            interval: 180
            repeat: false
            onTriggered: scopeRoot.finalizeDismiss()
        }

        NumberAnimation {
            id: countdownAnim
            target: scopeRoot
            property: "dismissProgress"
            from: 1.0
            to: 0.0
            duration: scopeRoot.autoDismissDuration
            easing.type: Easing.Linear
            running: false

            onFinished: {
                if (scopeRoot.toastActive && !scopeRoot.closing && scopeRoot.dismissProgress <= 0.01)
                    scopeRoot.dismiss();
            }
        }

        Widgets.StyledShadow {
            target: card
            blur: 0.70
            shadowOpacity: 0.50
            verticalOffset: 6
            opacity: card.opacity
            scale: card.scale
            transformOrigin: card.transformOrigin
        }

        // ──────────────────────────── Main Card ────────────────────────────
        Rectangle {
            id: card

            width: scopeRoot.cardWidth
            implicitHeight: contentColumn.implicitHeight + 24
            height: implicitHeight

            anchors {
                top: parent.top
                right: parent.right
                margins: 6
            }

            radius: 16
            color: AppearanceService.colSurfaceContainer
            border.width: 0
            clip: true

            transformOrigin: Item.TopRight
            opacity: scopeRoot.cardVisible ? 1.0 : 0.0
            scale: scopeRoot.cardVisible ? 1.0 : 0.94

            Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

            Widgets.DotGridTexture {
                anchors.fill: parent
                dotSpacing: 16
                dotOpacity: 0.03
            }

            HoverHandler {
                id: cardHover
                onHoveredChanged: {
                    scopeRoot.isHovered = cardHover.hovered;
                    if (cardHover.hovered) {
                        if (countdownAnim.running && !countdownAnim.paused)
                            countdownAnim.pause();
                    } else if (scopeRoot.toastActive && !scopeRoot.closing) {
                        if (countdownAnim.paused)
                            countdownAnim.resume();
                        else
                            scopeRoot.extendCountdown();
                    }
                }
            }

            TapHandler {
                acceptedButtons: Qt.MiddleButton
                onTapped: scopeRoot.dismiss()
            }

            ColumnLayout {
                id: contentColumn
                anchors {
                    top: parent.top
                    left: parent.left
                    right: parent.right
                    margins: 12
                }
                spacing: 10

                // ─────────────────── Top Row: Thumbnail + Header Info + Close ───────────────────
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    // Widescreen Preview Thumbnail (96×60px, 16:10)
                    Widgets.RippleButton {
                        id: thumbButton
                        implicitWidth: 96
                        implicitHeight: 60
                        buttonRadius: AppearanceService.rounding.small
                        colBackground: AppearanceService.colSurfaceContainerLowest
                        colBackgroundHover: AppearanceService.colSurfaceContainerLowest
                        border.width: 1
                        border.color: thumbHover.hovered
                            ? AppearanceService.colPrimary
                            : Qt.rgba(1, 1, 1, 0.08)
                        onClicked: scopeRoot.openEditor(false)

                        Behavior on border.color { ColorAnimation { duration: 120 } }

                        Image {
                            anchors.fill: parent
                            anchors.margins: 1
                            source: scopeRoot.tempPath.length > 0 ? ("file://" + scopeRoot.tempPath) : ""
                            fillMode: Image.PreserveAspectCrop
                            sourceSize.width: 280
                            cache: false
                            smooth: true
                            mipmap: true
                            asynchronous: true
                        }

                        // Hover Scrim
                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 1
                            radius: AppearanceService.rounding.small - 1
                            color: Qt.rgba(0, 0, 0, 0.45)
                            visible: opacity > 0.01
                            opacity: thumbHover.hovered ? 1.0 : 0.0

                            Behavior on opacity { NumberAnimation { duration: 120 } }

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: 4

                                Widgets.MaterialSymbol {
                                    text: "open_in_new"
                                    iconSize: 14
                                    color: "#ffffff"
                                }

                                Widgets.StyledText {
                                    text: "Satty"
                                    font.pixelSize: 10
                                    font.weight: Font.Medium
                                    color: "#ffffff"
                                }
                            }
                        }

                        HoverHandler {
                            id: thumbHover
                        }
                    }

                    // Textual Information & Status (Pure typography: bold title + muted subtitle)
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 3

                        Widgets.StyledText {
                            Layout.fillWidth: true
                            text: scopeRoot.wasSaved ? "Screenshot Saved" : "Screenshot Captured"
                            font.pixelSize: 12
                            font.weight: Font.Bold
                            color: AppearanceService.colOnSurface
                            elide: Text.ElideRight
                        }

                        Widgets.StyledText {
                            Layout.fillWidth: true
                            text: scopeRoot.wasSaved && scopeRoot.displayFileName.length > 0
                                ? scopeRoot.displayFileName
                                : "Copied to clipboard"
                            font.pixelSize: 10
                            font.weight: Font.Normal
                            color: AppearanceService.colOnSurfaceVariant
                            elide: Text.ElideMiddle
                            opacity: 0.85
                        }
                    }

                    // Dismiss Button
                    Widgets.RippleButton {
                        implicitWidth: 24
                        implicitHeight: 24
                        buttonRadius: AppearanceService.rounding.full
                        colBackground: "transparent"
                        colBackgroundHover: AppearanceService.colSurfaceContainerHighest
                        onClicked: scopeRoot.dismiss()

                        Widgets.MaterialSymbol {
                            anchors.centerIn: parent
                            text: "close"
                            iconSize: 14
                            color: AppearanceService.colOnSurfaceVariant
                        }
                    }
                }

                // ─────────────────── Action Row: Save (Secondary) on Left, Edit (Primary) on Right ───────────────────
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    // 1. SECONDARY (LEFT): Save Button (Outlined / Muted Pill)
                    Widgets.RippleButton {
                        Layout.fillWidth: true
                        implicitHeight: 30
                        buttonRadius: AppearanceService.rounding.small
                        colBackground: scopeRoot.wasSaved
                            ? AppearanceService.colPrimaryContainer
                            : "transparent"
                        colBackgroundHover: scopeRoot.wasSaved
                            ? AppearanceService.colPrimaryContainer
                            : AppearanceService.colSurfaceContainerHighest
                        border.width: 1
                        border.color: scopeRoot.wasSaved
                            ? Qt.alpha(AppearanceService.colPrimary, 0.6)
                            : AppearanceService.colOutlineVariant
                        onClicked: scopeRoot.saveToDisk()

                        Behavior on colBackground { ColorAnimation { duration: 140 } }
                        Behavior on border.color { ColorAnimation { duration: 140 } }

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 5

                            Widgets.MaterialSymbol {
                                text: scopeRoot.wasSaved ? "check" : "save"
                                iconSize: 14
                                color: scopeRoot.wasSaved
                                    ? AppearanceService.colOnPrimaryContainer
                                    : AppearanceService.colOnSurfaceVariant
                            }

                            Widgets.StyledText {
                                text: scopeRoot.wasSaved ? "Saved" : "Save"
                                font.pixelSize: 11
                                font.weight: Font.Medium
                                color: scopeRoot.wasSaved
                                    ? AppearanceService.colOnPrimaryContainer
                                    : AppearanceService.colOnSurface
                            }
                        }
                    }

                    // 2. OCR (MIDDLE): Copy text via Tesseract
                    Widgets.RippleButton {
                        Layout.fillWidth: true
                        implicitHeight: 30
                        buttonRadius: AppearanceService.rounding.small
                        colBackground: "transparent"
                        colBackgroundHover: AppearanceService.colSurfaceContainerHighest
                        border.width: 1
                        border.color: AppearanceService.colOutlineVariant
                        onClicked: scopeRoot.runOcr()

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 5

                            Widgets.MaterialSymbol {
                                text: "document_scanner"
                                iconSize: 14
                                color: AppearanceService.colOnSurfaceVariant
                            }

                            Widgets.StyledText {
                                text: "OCR"
                                font.pixelSize: 11
                                font.weight: Font.Medium
                                color: AppearanceService.colOnSurface
                            }
                        }
                    }

                    // 3. PRIMARY (RIGHT): Edit Button (Filled Accent Pill)
                    Widgets.RippleButton {
                        Layout.fillWidth: true
                        implicitHeight: 30
                        buttonRadius: AppearanceService.rounding.small
                        colBackground: AppearanceService.colPrimary
                        colBackgroundHover: Qt.lighter(AppearanceService.colPrimary, 1.1)
                        border.width: 0
                        onClicked: scopeRoot.openEditor(true)

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 5

                            Widgets.MaterialSymbol {
                                text: "draw"
                                iconSize: 14
                                color: AppearanceService.colOnPrimary
                            }

                            Widgets.StyledText {
                                text: "Edit"
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                color: AppearanceService.colOnPrimary
                            }
                        }
                    }
                }
            }

            // ─────────────────── Monolithic Integrated Full-Width Bottom Rail ───────────────────
            // Background track across entire width
            Rectangle {
                anchors {
                    left: parent.left
                    right: parent.right
                    bottom: parent.bottom
                }
                height: 2
                color: Qt.rgba(1, 1, 1, 0.08)
            }

            // Active countdown fill
            Rectangle {
                anchors {
                    left: parent.left
                    bottom: parent.bottom
                }
                height: 2
                width: card.width * scopeRoot.dismissProgress
                color: scopeRoot.isHovered
                    ? AppearanceService.colOnSurfaceVariant
                    : AppearanceService.colPrimary
                opacity: scopeRoot.isHovered ? 0.6 : 1.0

                Behavior on color { ColorAnimation { duration: 140 } }
                Behavior on opacity { NumberAnimation { duration: 140 } }
            }
        }
    }
}
