pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "../services"
import "../widgets"
import "../screenshot"

/**
 * QuickPanel.qml — Aurora Glass Control Center.
 *
 * Glass panel (gradient fill, top specular, hairline, blurred shadow), the
 * window is inflated by shadowMargin so the blur has room; a Region mask
 * keeps input on the card. Subpages and all bindings unchanged.
 */
Scope {
    id: root

    property bool isOpen: false
    property bool sourcesOpen: false
    property string activeSubpage: "main" // "main" | "network" | "bluetooth" | "customize"
    property string pendingSessionAction: ""
    readonly property int shadowMargin: 0

    Timer {
        id: sessionConfirmTimer
        interval: 4000
        repeat: false
        onTriggered: root.pendingSessionAction = ""
    }

    // Bar position helpers — reactive to AppearanceService.barPosition
    readonly property bool barIsBottom:   AppearanceService.barPosition === "bottom"
    readonly property bool barIsLeft:     AppearanceService.barPosition === "left"
    readonly property bool barIsRight:    AppearanceService.barPosition === "right"
    readonly property bool barIsVertical: barIsLeft || barIsRight
    readonly property bool barIsTop:      AppearanceService.barPosition === "top"

    // The panel grows out of the control-centre island instead of floating near
    // it: a short neck bridges the gap, filleted into both surfaces so the two
    // read as one piece of material.
    // Runs from the card down past the bar's top edge: the island itself is on
    // the overlay layer and paints over the end of it, so the join has no seam.
    readonly property int neckHeight: 14 + Math.round(root.hullFace)
    readonly property int neckFillet: 10
    /// Gap kept from the screen edge the panel is not welded to.
    readonly property int panelEdgeMargin: 12
    readonly property int hullFillet: 16
    // The fillet continues the bar's own surface up into the panel's side, so it
    // carries the hull's colour and translucency rather than the card's.
    readonly property color hullColour: Qt.rgba(GlobalService.barSurfaceColour.r,
                                                GlobalService.barSurfaceColour.g,
                                                GlobalService.barSurfaceColour.b,
                                                GlobalService.barSurfaceOpacity)
    // The panel's own material, from the palette rather than from three
    // hardcoded near-blacks: it was the last surface in the shell that did not
    // follow the wallpaper.
    //
    // On a welded edge the bottom of the card is the bar's colour, so the two
    // meet with no seam to see; unwelded it keeps its own darker foot.
    readonly property color panelTop: AppearanceService.isLiquidGlass
        ? (AppearanceService.isDark ? Qt.rgba(0.08, 0.12, 0.19, 0.42) : Qt.rgba(0.95, 0.98, 1.0, 0.56))
        : root.tint(AppearanceService.colSurfaceContainer, 0.94)
    readonly property color panelMid: AppearanceService.isLiquidGlass
        ? (AppearanceService.isDark ? Qt.rgba(0.06, 0.10, 0.16, 0.44) : Qt.rgba(0.93, 0.97, 1.0, 0.58))
        : root.tint(AppearanceService.colSurfaceContainerLow, 0.96)
    readonly property color panelEdge: root.hullWeld
        ? root.hullColour
        : (AppearanceService.isLiquidGlass
            ? (AppearanceService.isDark ? Qt.rgba(0.05, 0.08, 0.14, 0.48) : Qt.rgba(0.92, 0.96, 1.0, 0.62))
            : root.tint(AppearanceService.colSurfaceContainerLowest, 0.98))
    readonly property color panelHairline: Qt.rgba(1, 1, 1, 0.10)

    function tint(base: color, alpha: real): color {
        const c = Qt.color(base);
        return Qt.rgba(c.r, c.g, c.b, alpha);
    }
    // Which surface, if any, this panel may weld itself to. The bar has three
    // background modes and three autohide modes; each combination gets the join
    // that is actually true on screen instead of one guess covering all of them.
    //   "hull"   — a continuous bar surface is drawn: meet it edge to edge.
    //   "island" — no hull (transparent bar) but the islands are up: grow out of
    //              the island that opened the panel.
    //   "none"   — the bar is hidden: stay a detached, fully rounded card.
    readonly property string weldMode: {
        if (root.barIsTop)                        return "none";   // panel does not hang from a top bar here
        if (!GlobalService.barRevealed)           return "none";
        if (GlobalService.barSurfaceVisible)      return "hull";
        if (GlobalService.quickPanelAnchorX >= 0) return "island";
        return "none";
    }

    // Which edge of the panel touches the bar. Everything below is written
    // against this instead of assuming a bottom bar.
    readonly property string weldSide: root.barIsBottom ? "bottom"
                                     : root.barIsLeft   ? "left"
                                     : root.barIsRight  ? "right" : "none"
    readonly property bool weldOnSide: root.weldSide === "left" || root.weldSide === "right"

    readonly property bool neckVisible: root.weldMode === "island"
    readonly property bool hullWeld: root.weldMode === "hull"

    // Distance from the screen edge to the hull's near face.
    readonly property real hullFace: GlobalService.barWindowThickness > 0
        ? GlobalService.barWindowThickness - GlobalService.barSurfaceInset
        : AppearanceService.barCustomHeight

    function toggle(): void { if (root.isOpen) root.close(); else root.open(); }
    function open(): void {
        root.activeSubpage = "main";
        root.isOpen = true;
        GlobalService.quickPanelOpen = true;
        // Airplane mode and the recorder can be flipped from outside the panel;
        // read their real state rather than trusting what we last set.
        root.refreshOptionalState();
    }
    function close(): void {
        root.isOpen = false; root.activeSubpage = "main"; GlobalService.quickPanelOpen = false;
    }
    function showSubpage(page: string): void { root.activeSubpage = page; }
    function backToMain(): void { root.activeSubpage = "main"; }

    /// Ticks only while the panel is up: a clock nobody is looking at does not
    /// need to wake the process every second.
    property date now: new Date()

    Timer {
        interval: 1000
        repeat: true
        running: root.isOpen
        triggeredOnStart: true
        onTriggered: root.now = new Date()
    }

    Process { id: sessionProc }

    /// Тёплый экран и бодрствование. Спрашиваются у системы, а не помнятся:
    /// hyprsunset и hypridle можно запустить и убить мимо панели. Делает это
    /// DesktopToggles — одна реализация на обе панели.
    // Состояние и переключение — у DesktopToggles: тумблер один, а панелей
    // теперь две, и второй реализации у него быть не должно.
    readonly property bool nightLight: DesktopToggles.nightLight
    readonly property bool keepAwake: DesktopToggles.keepAwake
    property bool sinksOpen: false
    property bool calendarOpen: false

    onIsOpenChanged: if (!root.isOpen) { root.sinksOpen = false; root.sourcesOpen = false; root.calendarOpen = false; root.pendingSessionAction = ""; sessionConfirmTimer.stop(); }

    Process { id: pickerProc }

    /// The panel gets out of the way first: a region selection cannot happen
    /// under a panel that owns the pointer, and a colour under it would be the
    /// panel's own.
    function quickAction(action: string): void {
        root.close();
        switch (action) {
        case "snip":
            snipTimer.restart();
            return;
        case "pick":
            // hyprpicker leaves the value on the clipboard, which is the only
            // thing anybody wants a colour picker for.
            pickerProc.command = ["sh", "-c", "hyprpicker -a -f hex"];
            pickerProc.running = true;
            return;
        case "clip":
            pickerProc.command = ["sh", "-c",
                "selection=$(cliphist list | fuzzel --dmenu 2>/dev/null) || exit 0; [ -n \"$selection\" ] || exit 0; printf '%s\\n' \"$selection\" | cliphist decode | wl-copy"];
            pickerProc.running = true;
            return;
        }
    }

    Timer {
        id: snipTimer
        interval: AppearanceService.anim.emphasized + 60
        onTriggered: {
            if (typeof ScreenshotManager !== "undefined")
                ScreenshotManager.captureRegion();
        }
    }

    function toggleNightLight(): void {
        DesktopToggles.toggleNightLight();
    }

    function toggleKeepAwake(): void {
        DesktopToggles.toggleKeepAwake();
    }

    // ── the optional toggles ─────────────────────────────────────────────
    //
    // Every one of these is backed by something actually installed on this
    // machine -- rfkill, wf-recorder, hyprsunset, the shell's own services.
    // A switch that reaches nothing is worse than no switch.

    property bool airplane: false
    property bool recording: false

    function toggleAirplane(): void {
        // rfkill, not NetworkManager: it is the one lever that takes every
        // radio down together, which is what the word means.
        rfkillProc.command = root.airplane
            ? ["sh", "-c", "rfkill unblock all"]
            : ["sh", "-c", "rfkill block all"];
        rfkillProc.running = true;
        root.airplane = !root.airplane;
    }

    function toggleRecording(): void {
        if (recordProc.running) return;
        recordProc.command = ["python3", Quickshell.env("HOME") + "/.config/quickshell/quasar/quicksettings/record_control.py", root.recording ? "stop" : "start"];
        recordProc.running = true;
    }

    function toggleTheme(): void {
        DesktopToggles.toggleTheme();
    }

    function openWallpapers(): void {
        root.close();
        wallpaperProc.command = ["sh", "-c",
            Quickshell.env("HOME") + "/.config/hypr/scripts/wallpaper-picker.sh"];
        wallpaperProc.running = true;
    }

    Process { id: rfkillProc }
    Process {
        id: recordProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const result = JSON.parse(text);
                    root.recording = !!result.recording;
                    if (!result.ok) NotificationService.notify("Screen recording", "Recording error", result.error || "Could not change recording", "normal", 5000);
                } catch (error) { NotificationService.notify("Screen recording", "Recording error", "Could not read recorder status", "normal", 5000); }
            }
        }
        onExited: recordStatusTimer.restart()
    }
    Timer { id: recordStatusTimer; interval: 700; onTriggered: if (!recordQuery.running) recordQuery.running = true }
    Timer {
        interval: 2500
        repeat: true
        running: root.recording || root.isOpen
        onTriggered: if (!recordProc.running && !recordQuery.running) recordQuery.running = true
    }
    Process { id: wallpaperProc }

    /// Mirrors the state of things the panel does not own, so a toggle that was
    /// flipped elsewhere still reads correctly when the panel opens.
    function refreshOptionalState(): void {
        airplaneQuery.running = true;
        recordQuery.running = true;
        PowerProfileService.refresh();
    }

    Process {
        id: airplaneQuery
        command: ["sh", "-c", "rfkill list | grep -c 'Soft blocked: yes' || true"]
        stdout: StdioCollector {
            onStreamFinished: root.airplane = parseInt(text.trim(), 10) > 0
        }
    }

    Process {
        id: recordQuery
        command: ["python3", Quickshell.env("HOME") + "/.config/quickshell/quasar/quicksettings/record_control.py", "status"]
        stdout: StdioCollector {
            onStreamFinished: { try { root.recording = !!JSON.parse(text).recording; } catch (error) { root.recording = false; } }
        }
    }


    /// Leaving the session. Each goes through loginctl / hyprctl rather than
    /// through a desktop-specific helper that may not be installed.
    function session(action: string): void {
        if (action === "reboot" || action === "poweroff" || action === "logout") {
            if (root.pendingSessionAction !== action) {
                root.pendingSessionAction = action;
                sessionConfirmTimer.restart();
                return;
            }
            root.pendingSessionAction = "";
            sessionConfirmTimer.stop();
        }
        root.close();
        switch (action) {
        case "settings":
            GlobalService.openSettingsHub();
            return;
        case "lock":
            LockscreenService.lock();
            return;
        case "logout":
            // This Hyprland parses dispatches as Lua: the bare word `exit` is
            // rejected outright ("expected a dispatcher"), so the panel closed
            // and the session stayed exactly where it was.
            sessionProc.command = ["hyprctl", "dispatch", "hl.dsp.exit()"];
            break;
        case "reboot":
            sessionProc.command = ["systemctl", "reboot"];
            break;
        case "poweroff":
            sessionProc.command = ["systemctl", "poweroff"];
            break;
        default:
            return;
        }
        sessionProc.running = true;
    }

    function getWifiIcon(): string {
        if (!NetworkService.wifiEnabled) return "wifi_off";
        if (NetworkService.isEthernetConnected) return "lan";
        const sig = NetworkService.activeSignal;
        if (sig >= 75) return "wifi";
        if (sig >= 50) return "wifi_2_bar";
        if (sig >= 25) return "wifi_1_bar";
        if (sig > 0)  return "wifi_1_bar";
        // Connected but with no strength figure yet is still connected. The
        // struck-out glyph says the radio is off, which is a different claim
        // and the wrong one -- the tile beside it was reading "Connected".
        return NetworkService.activeSsid !== "" ? "wifi" : "wifi_off";
    }

    Connections {
        target: GlobalService
        function onQuickPanelToggleRequested() { root.toggle(); }
        function onQuickPanelOpenRequested() { root.open(); }
        function onQuickPanelCloseRequested() { root.close(); }
        function onQuickPanelSubpageRequested(subpage) {
            root.open();
            root.showSubpage(subpage);
        }
    }

    Connections {
        target: (typeof ShellRoot !== "undefined") ? ShellRoot : null
        function onQuickPanelToggleRequested() { root.toggle(); }
    }

    HyprlandFocusGrab {
        id: focusGrab
        active: root.isOpen
        windows: [panelWindow]
        onCleared: {
            if (typeof ScreenshotManager !== "undefined" && ScreenshotManager.isBusyOrRecent) return;
            root.close();
        }
    }

    Connections {
        target: (typeof ScreenshotManager !== "undefined") ? ScreenshotManager : null
        function onCaptureCompleted(tempPath) { root.rearmFocusGrab(); }
        function onCaptureCancelled(reason) { root.rearmFocusGrab(); }
        function onCaptureFailed(reason) { root.rearmFocusGrab(); }
    }

    Timer {
        id: grabRearmTimer
        interval: 250
        repeat: false
        onTriggered: {
            if (root.isOpen) {
                focusGrab.active = true;
            }
        }
    }

    function rearmFocusGrab() {
        if (!root.isOpen) return;
        focusGrab.active = false;
        grabRearmTimer.restart();
    }

    PanelWindow {
        id: panelWindow
        visible: AppearanceService.ready && (root.isOpen || hideDelay.running)
        color: "transparent"

        WlrLayershell.namespace: "quickshell:quicksettings"
        WlrLayershell.layer: WlrLayer.Top
        exclusionMode: ExclusionMode.Ignore
        exclusiveZone: 0

        // A column down the edge of the screen rather than a card hanging off
        // the bar: at this size the panel is a place you go, and a place you go
        // has somewhere to be.
        anchors {
            top: true
            bottom: true
            left: root.barIsLeft
            right: !root.barIsLeft
        }

        // The welded edge sits on the bar's face in hull mode and runs all the
        // way to the screen edge in island mode, where the neck has to reach
        // past the bar's own window to meet the island.
        // Sits on the bar's face. The unwelded case used to add another 14 px
        // on top of the bar's thickness, which with a top bar (where welding is
        // switched off entirely) left the panel hanging in mid-air below it.
        readonly property int weldMargin: root.weldMode === "island" ? 0
                                        : Math.round(root.hullFace)

        // Clears the bar on whichever edge it is on, and nothing else: the
        // panel runs from the top of the screen to the bar's face.
        margins {
            top:    root.barIsTop ? panelWindow.weldMargin : 0
            bottom: root.barIsBottom ? panelWindow.weldMargin : 0
            left:   root.barIsLeft ? panelWindow.weldMargin : 0
            right:  root.barIsRight ? panelWindow.weldMargin : 0
        }

        implicitWidth: 392

        // Input stays on the card: the neck is decoration, clicks over it fall
        // through to whatever is behind.
        //
        // Spelled out as geometry rather than `item: cardContainer`, because an
        // item-shaped region takes the item's *transform* with it. The card
        // enters on a Translate, and the region kept the 34 px offset it was
        // committed with, leaving a dead strip down the panel's leading edge:
        // a click there fell past the panel, Hyprland saw a press outside the
        // focus grab and closed the panel. The only controls that live in that
        // strip are the slider glyphs, which is why it looked like the mute
        // button was killing the control centre.
        mask: Region {
            x: cardContainer.x
            y: cardContainer.y
            width: cardContainer.width
            height: cardContainer.height
        }

        // ── Weld ───────────────────────────────────────────────────────────
        //
        // Flush to the screen edge on one side and to the bar on the other, so
        // there is exactly one corner between the two: the inner one. Filling
        // it concavely is what stops the panel reading as a window resting on
        // a strip.
        InvertedCorner {
            visible: root.hullWeld && cardContainer.opacity > 0.01
            opacity: cardContainer.opacity
            anchors {
                right: root.barIsLeft ? undefined : cardContainer.left
                left: root.barIsLeft ? cardContainer.right : undefined
                bottom: root.barIsBottom ? cardContainer.bottom : undefined
                top: root.barIsBottom ? undefined : cardContainer.top
            }
            size: root.hullFillet
            corner: root.barIsBottom
                ? (root.barIsLeft ? InvertedCorner.Corner.BottomLeft : InvertedCorner.Corner.BottomRight)
                : (root.barIsLeft ? InvertedCorner.Corner.TopLeft : InvertedCorner.Corner.TopRight)
            color: root.hullColour
        }

        // ── Neck: the panel's material running down into the island ────────
        //
        // Analytic rather than blurred: the fillet is an exact circular arc, so
        // it stays crisp at any size and costs nothing to draw. A blurred
        // metaball join would fuse shapes it was never told about, at the price
        // of waists and lumps; here the geometry is known, so the exact form wins.
        Item {
            id: neck

            readonly property real span: Math.max(
                (root.weldOnSide ? GlobalService.quickPanelAnchorHeight
                                 : GlobalService.quickPanelAnchorWidth) + 16, 34)

            readonly property real panelNearEdge: root.weldOnSide
                ? 0
                : (panelWindow.screen ? panelWindow.screen.width : 0)
                  - (root.barIsLeft ? 0 : root.panelEdgeMargin) - panelWindow.width

            readonly property real wantedPos: root.weldOnSide
                ? (GlobalService.quickPanelAnchorY >= 0
                   ? GlobalService.quickPanelAnchorY - span / 2
                   : panelWindow.height - span - 12)
                : (GlobalService.quickPanelAnchorX >= 0
                   ? GlobalService.quickPanelAnchorX - panelNearEdge - span / 2
                   : panelWindow.width - span - 12)

            readonly property bool flushStart: wantedPos <= 0
            readonly property bool flushEnd: root.weldOnSide
                ? wantedPos + span >= panelWindow.height
                : wantedPos + span >= panelWindow.width

            visible: root.neckVisible && cardContainer.opacity > 0.01
            opacity: cardContainer.opacity

            width: root.weldOnSide ? root.neckHeight : span
            height: root.weldOnSide ? span : root.neckHeight
            x: root.weldSide === "left" ? 0
             : root.weldSide === "right" ? panelWindow.width - width
             : Math.max(0, Math.min(wantedPos, panelWindow.width - width))
            y: root.weldOnSide ? Math.max(0, Math.min(wantedPos, panelWindow.height - height))
                               : panelWindow.height - height

            Rectangle {
                anchors.fill: parent
                color: root.panelEdge
                bottomLeftRadius:  root.weldSide === "bottom" ? 0 : root.neckFillet
                bottomRightRadius: root.weldSide === "bottom" ? 0 : root.neckFillet
                topLeftRadius:     0
                topRightRadius:    0
            }

            // The card's hairline continues along the neck's free sides.
            Rectangle {
                visible: !neck.flushStart && !root.weldOnSide
                width: 1; height: parent.height - root.neckFillet
                color: root.panelHairline
            }
            Rectangle {
                visible: !neck.flushEnd && !root.weldOnSide
                x: parent.width - 1
                width: 1; height: parent.height - root.neckFillet
                color: root.panelHairline
            }

            // Flares where the neck leaves the card.
            InvertedCorner {
                visible: !neck.flushStart && !root.weldOnSide
                anchors { right: parent.left; top: parent.top }
                size: root.neckFillet
                corner: InvertedCorner.Corner.TopRight
                color: root.panelEdge
            }
            InvertedCorner {
                visible: !neck.flushEnd && !root.weldOnSide
                anchors { left: parent.right; top: parent.top }
                size: root.neckFillet
                corner: InvertedCorner.Corner.TopLeft
                color: root.panelEdge
            }
            InvertedCorner {
                visible: root.weldSide === "left"
                anchors { left: parent.left; bottom: parent.top }
                size: root.neckFillet
                corner: InvertedCorner.Corner.BottomLeft
                color: root.panelEdge
            }
            InvertedCorner {
                visible: root.weldSide === "left"
                anchors { left: parent.left; top: parent.bottom }
                size: root.neckFillet
                corner: InvertedCorner.Corner.TopLeft
                color: root.panelEdge
            }
            InvertedCorner {
                visible: root.weldSide === "right"
                anchors { right: parent.right; bottom: parent.top }
                size: root.neckFillet
                corner: InvertedCorner.Corner.BottomRight
                color: root.panelEdge
            }
            InvertedCorner {
                visible: root.weldSide === "right"
                anchors { right: parent.right; top: parent.bottom }
                size: root.neckFillet
                corner: InvertedCorner.Corner.TopRight
                color: root.panelEdge
            }
        }

        Timer {
            id: hideDelay
            interval: 150
        }

        Connections {
            target: root
            function onIsOpenChanged() {
                if (root.isOpen) hideDelay.stop();
                else hideDelay.restart();
            }
        }

        Rectangle {
            id: cardContainer
            anchors.fill: parent
            // Flush to the screen edge and to the bar; only the free side pulls
            // in, and only far enough for its fillet.
            anchors.leftMargin: root.barIsLeft ? 0 : (root.hullWeld ? root.hullFillet : 0)
            anchors.rightMargin: root.barIsLeft ? (root.hullWeld ? root.hullFillet : 0) : 0
            anchors.topMargin: 0
            anchors.bottomMargin: 0
            // Square where it meets the screen edge and the bar, rounded on the
            // corners that are actually corners.
            // Rounded on the corners that face open screen, square only where
            // the panel runs into the screen edge -- the same rule the bottom
            // two follow. Squaring the top as well, so it met the bar with no
            // seam, made the panel read as a slab pushed up against the bar
            // instead of a card hanging from it.
            topLeftRadius: root.barIsLeft ? 0 : CCTheme.panelRadius
            topRightRadius: root.barIsLeft ? CCTheme.panelRadius : 0
            bottomLeftRadius: root.barIsBottom || root.barIsLeft ? 0 : CCTheme.panelRadius
            bottomRightRadius: root.barIsBottom || !root.barIsLeft ? 0 : CCTheme.panelRadius
            antialiasing: true
            clip: true

            gradient: Gradient {
                orientation: Gradient.Vertical
                GradientStop { position: 0.0; color: root.panelTop }
                GradientStop { position: 0.62; color: root.panelMid }
                GradientStop { position: 1.0; color: root.panelEdge }
            }

            border.width: 1
            border.color: AppearanceService.isLiquidGlass
                ? AppearanceService.glassRim
                : Qt.alpha(AppearanceService.colOnSurface, 0.08)

            LiquidGlassOverlay {
                topLeftRadius: cardContainer.topLeftRadius
                topRightRadius: cardContainer.topRightRadius
                bottomLeftRadius: cardContainer.bottomLeftRadius
                bottomRightRadius: cardContainer.bottomRightRadius
                sheenOpacity: 0.16
                showBorder: false
            }

            // The card's hairline would draw a seam straight across the joint,
            // so on the welded edge it is painted over with the card's own fill.
            Rectangle {
                visible: root.hullWeld
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                anchors.margins: 1
                height: 2
                color: root.panelEdge
            }

            transformOrigin: {
                if (root.barIsBottom && root.barIsLeft) return Item.BottomLeft;
                if (root.barIsBottom) return Item.BottomRight;
                if (root.barIsLeft)   return Item.TopLeft;
                return Item.TopRight;
            }
            opacity: root.isOpen ? 1.0 : 0.0
            transform: Translate {
                x: root.isOpen ? 0 : (root.barIsLeft ? -34 : 34)
                Behavior on x {
                    NumberAnimation {
                        duration: AppearanceService.anim.emphasized
                        easing.type: Easing.Bezier
                        easing.bezierCurve: AppearanceService.anim.emphasizedCurve
                    }
                }
            }

            Behavior on opacity {
                NumberAnimation {
                    duration: AppearanceService.anim.normal
                    easing.type: Easing.Bezier
                    easing.bezierCurve: AppearanceService.anim.emphasizedCurve
                }
            }


            // ── Session row ────────────────────────────────────────────────
            //
            // Anchored to the card instead of riding in the header layout.
            // Inside the layout its right edge was set by arithmetic across
            // three nested layouts and a negative margin, and it came out
            // 35 px shy of the corner however the margin was tuned; the mask
            // bug taught the same lesson -- when a thing has to line up with
            // an edge, give it that edge, not a sum that should equal it.
            RowLayout {
                id: powerRow
                z: 10
                visible: panelHeader.visible
                anchors.right: cardContainer.right
                anchors.top: cardContainer.top
                anchors.rightMargin: 8
                anchors.topMargin: 16
                spacing: 5

                Repeater {
                    model: [
                        { icon: "settings",      tip: LocaleService.t("quick.settings", "Settings"), act: "settings", danger: false },
                        { icon: "lock",          tip: LocaleService.t("quick.lock", "Lock"),     act: "lock",     danger: false },
                        { icon: "logout",        tip: LocaleService.t("quick.logout", "Log out"),  act: "logout",   danger: false },
                        { icon: "restart_alt",   tip: LocaleService.t("quick.restart", "Restart"),  act: "reboot",   danger: false },
                        { icon: "power_settings_new", tip: LocaleService.t("quick.power", "Shut down"), act: "poweroff", danger: true }
                    ]

                    Rectangle {
                        required property var modelData
                        readonly property bool isArmed: root.pendingSessionAction === modelData.act
                        implicitWidth: 36
                        implicitHeight: 36
                        radius: height / 2
                        color: isArmed
                            ? (modelData.act === "poweroff"
                                ? Qt.rgba(0.95, 0.28, 0.25, 0.88)
                                : Qt.rgba(0.98, 0.62, 0.18, 0.88))
                            : (powerArea.containsMouse
                                ? (modelData.danger ? Qt.rgba(0.90, 0.25, 0.28, 0.30)
                                                    : Qt.alpha(AppearanceService.colPrimary, 0.18))
                                : (AppearanceService.isLiquidGlass ? AppearanceService.glassPillFill
                                                                   : Qt.alpha(AppearanceService.colOnSurface, 0.07)))
                        border.width: isArmed ? 1.5 : (AppearanceService.isLiquidGlass ? 1 : 0)
                        border.color: isArmed ? "#FFFFFF" : AppearanceService.glassRimSoft
                        Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }

                        MaterialSymbol {
                            anchors.centerIn: parent
                            iconSize: 18
                            text: parent.isArmed ? "check" : modelData.icon
                            color: parent.isArmed ? "#ffffff"
                                 : powerArea.containsMouse && modelData.danger ? "#ffffff"
                                 : powerArea.containsMouse ? AppearanceService.colPrimary
                                 : AppearanceService.colOnSurfaceVariant
                        }

                        MouseArea {
                            id: powerArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.session(modelData.act)
                        }
                    }
                }
            }

            Rectangle {
                id: sessionConfirmHint
                z: 10
                visible: panelHeader.visible && root.pendingSessionAction !== ""
                anchors.right: powerRow.right
                anchors.top: powerRow.bottom
                anchors.topMargin: 6
                height: 22
                width: confirmHintText.implicitWidth + 16
                radius: 11
                color: root.pendingSessionAction === "poweroff"
                    ? Qt.rgba(0.95, 0.28, 0.25, 0.90)
                    : Qt.rgba(0.98, 0.62, 0.18, 0.90)
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.45)

                Text {
                    id: confirmHintText
                    anchors.centerIn: parent
                    color: "#FFFFFF"
                    font.family: AppearanceService.fontFamily
                    font.pixelSize: 10
                    font.weight: Font.DemiBold
                    text: root.pendingSessionAction === "poweroff"
                        ? LocaleService.t("quick.confirm_power", "Click again to confirm Shut down")
                        : (root.pendingSessionAction === "reboot"
                            ? LocaleService.t("quick.confirm_reboot", "Click again to confirm Restart")
                            : LocaleService.t("quick.confirm_logout", "Click again to confirm Log out"))
                }
            }

            // ── Header ──────────────────────────────────────────────────────
            //
            // Pinned: the clock and the way out of the session are the two
            // things you should never have to scroll for.
            ColumnLayout {
                id: panelHeader
                visible: root.activeSubpage === "main"
                anchors { left: parent.left; right: parent.right; top: parent.top }
                anchors.margins: 14
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0

                        StyledText {
                            text: Qt.formatTime(root.now, "HH:mm")
                            font.family: AppearanceService.fontFamilyMono
                            font.pixelSize: 30
                            font.weight: AppearanceService.fontWeight.cardTitle
                            color: AppearanceService.colOnSurface
                        }

                        RowLayout {
                            spacing: 4

                            StyledText {
                                text: root.now.toLocaleDateString(Qt.locale(LocaleService.localeName), "dddd, d MMMM")
                                font.pixelSize: AppearanceService.fontSize.small + 2
                                color: root.calendarOpen ? AppearanceService.colPrimary
                                                         : AppearanceService.colOnSurfaceVariant
                                Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }
                            }

                            MaterialSymbol {
                                iconSize: 15
                                text: root.calendarOpen ? "expand_less" : "expand_more"
                                color: AppearanceService.colOnSurfaceVariant
                            }

                            HoverHandler { cursorShape: Qt.PointingHandCursor }
                            TapHandler { onTapped: root.calendarOpen = !root.calendarOpen }
                        }
                    }

                }

                PanelCalendar {
                    Layout.fillWidth: true
                    visible: root.calendarOpen
                    today: root.now
                }

                // ── Quick actions ───────────────────────────────────────────
                //
                // The three things people reach for that are not a setting:
                // take a shot of something, find out what colour something is,
                // get back something they copied.
                RowLayout {
                    Layout.fillWidth: true
                    Layout.bottomMargin: 2
                    spacing: 6

                    Repeater {
                        model: [
                            { icon: "screenshot_region", label: LocaleService.t("quick.snip", "Снимок"),      act: "snip" },
                            { icon: "colorize",          label: LocaleService.t("quick.pick", "Пипетка"),    act: "pick" },
                            { icon: "content_paste",     label: LocaleService.t("quick.clipboard", "Буфер"), act: "clip" }
                        ]

                        Rectangle {
                            required property var modelData
                            Layout.fillWidth: true
                            implicitHeight: 42
                            radius: AppearanceService.rounding.medium
                            // At rest these are almost not there: they are
                            // shortcuts, not settings, and three filled slabs
                            // under the clock read louder than the clock.
                            color: actionHover.hovered ? Qt.alpha(AppearanceService.colPrimary, 0.18)
                                                       : Qt.alpha(AppearanceService.colOnSurface, 0.04)
                            Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }

                            scale: actionTap.pressed ? 0.95 : 1
                            Behavior on scale {
                                NumberAnimation {
                                    duration: AppearanceService.anim.fast
                                    easing.type: Easing.Bezier
                                    easing.bezierCurve: AppearanceService.anim.springCurve
                                }
                            }

                            ColumnLayout {
                                anchors.centerIn: parent
                                spacing: 1

                                MaterialSymbol {
                                    Layout.alignment: Qt.AlignHCenter
                                    iconSize: 17
                                    text: modelData.icon
                                    color: actionHover.hovered ? AppearanceService.colPrimary
                                                               : AppearanceService.colOnSurfaceVariant
                                }

                                StyledText {
                                    Layout.alignment: Qt.AlignHCenter
                                    text: modelData.label
                                    font.pixelSize: AppearanceService.fontSize.tiny + 3
                                    color: actionHover.hovered ? AppearanceService.colPrimary
                                                               : AppearanceService.colOnSurfaceVariant
                                }
                            }

                            HoverHandler { id: actionHover; cursorShape: Qt.PointingHandCursor }
                            TapHandler { id: actionTap; onTapped: root.quickAction(modelData.act) }
                        }
                    }
                }

                // No rule here. The gap between the actions and the toggles
                // already says they are different things; a hairline across the
                // panel only adds an edge to look at.
            }

            // ── Main Content View ───────────────────────────────────────────
            Flickable {
                id: mainScroll
                visible: root.activeSubpage === "main"
                anchors {
                    left: parent.left
                    right: parent.right
                    top: panelHeader.bottom
                    bottom: parent.bottom
                }
                anchors.topMargin: 4
                clip: true
                contentHeight: mainContentLayout.implicitHeight + 24
                boundsBehavior: Flickable.StopAtBounds

                ScrollBar.vertical: ScrollBar {
                    policy: ScrollBar.AsNeeded
                    contentItem: Rectangle {
                        implicitWidth: 4
                        radius: 2
                        color: Qt.alpha(AppearanceService.colOnSurfaceVariant, parent.pressed ? 0.8 : 0.4)
                    }
                }

            ColumnLayout {
                id: mainContentLayout
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 14
                spacing: 10




                // 2x2 Quick Toggle Grid
                GridLayout {
                    Layout.fillWidth: true
                    columns: 2
                    columnSpacing: 8
                    rowSpacing: 8

                    // 1. Wi-Fi
                    QuickToggle {
                        Layout.fillWidth: true
                        icon: root.getWifiIcon()
                        label: LocaleService.t("quick.wifi", "Wi-Fi")
                        subLabel: NetworkService.wifiEnabled
                                  ? (NetworkService.activeSsid !== "" ? NetworkService.activeSsid : "Not connected")
                                  : "Off"
                        active: NetworkService.wifiEnabled
                        hasSubpage: true
                        iconSize: 17
                        onToggled: NetworkService.toggleWifi()
                        onSubpageRequested: root.showSubpage("network")
                    }

                    // 2. Bluetooth
                    QuickToggle {
                        Layout.fillWidth: true
                        icon: BluetoothService.enabled ? "bluetooth" : "bluetooth_disabled"
                        label: LocaleService.t("quick.bluetooth", "Bluetooth")
                        subLabel: BluetoothService.enabled
                                  ? (BluetoothService.connectedCount > 0
                                     ? BluetoothService.connectedCount + " " + LocaleService.t("quick.devices", "Devices")
                                     : LocaleService.t("quick.on", "On"))
                                  : LocaleService.t("quick.off", "Off")
                        active: BluetoothService.enabled
                        hasSubpage: true
                        iconSize: 17
                        onToggled: BluetoothService.togglePower()
                        onSubpageRequested: root.showSubpage("bluetooth")
                    }

                    // 3. Performance / Power Profile (Interactive)
                    QuickToggle {
                        visible: AppearanceService.isTileOn("performance")
                        Layout.fillWidth: true
                        icon: PowerProfileService.isPerformance ? "speed" : (PowerProfileService.isSaver ? "eco" : "balance")
                        label: LocaleService.t("quick.performance", "Режим")
                        subLabel: {
                            if (PowerProfileService.currentProfile === "performance") return LocaleService.t("quick.perf_high", "Мощный");
                            if (PowerProfileService.currentProfile === "power-saver") return LocaleService.t("quick.perf_saver", "Экономный");
                            return LocaleService.t("quick.perf_balanced", "Баланс");
                        }
                        active: PowerProfileService.isPerformance
                        iconSize: 17
                        onToggled: PowerProfileService.cycleNext()
                    }

                    // 4. Do Not Disturb
                    QuickToggle {
                        visible: AppearanceService.isTileOn("dnd")
                        Layout.fillWidth: true
                        icon: GlobalService.dndEnabled ? "do_not_disturb_on" : "do_not_disturb_off"
                        label: LocaleService.t("quick.dnd", "Do Not Disturb")
                        subLabel: GlobalService.dndEnabled ? LocaleService.t("quick.muted", "Без звука") : LocaleService.t("quick.off", "Выкл")
                        active: GlobalService.dndEnabled
                        iconSize: 17
                        onToggled: GlobalService.toggleDnd()
                    }

                    // 5. Night light -- hyprsunset, which is installed here.
                    QuickToggle {
                        visible: AppearanceService.isTileOn("nightlight")
                        Layout.fillWidth: true
                        icon: root.nightLight ? "nightlight" : "wb_sunny"
                        label: LocaleService.t("quick.nightlight", "Ночной свет")
                        subLabel: root.nightLight ? "4000K" : LocaleService.t("quick.off", "Выкл")
                        active: root.nightLight
                        iconSize: 17
                        onToggled: root.toggleNightLight()
                    }

                    // 6. Keep awake -- an idle daemon that is paused rather
                    // than killed, so the user's own settings come back with it.
                    QuickToggle {
                        visible: AppearanceService.isTileOn("keepawake")
                        Layout.fillWidth: true
                        icon: root.keepAwake ? "coffee" : "bedtime"
                        label: LocaleService.t("quick.keep_awake", "Не спать")
                        subLabel: root.keepAwake ? LocaleService.t("quick.idle_paused", "Пауза сна") : LocaleService.t("quick.normal", "Обычный")
                        active: root.keepAwake
                        iconSize: 17
                        onToggled: root.toggleKeepAwake()
                    }

                    // ── the optional ones, off until asked for ──────────────

                    QuickToggle {
                        visible: AppearanceService.isTileOn("mic")
                        Layout.fillWidth: true
                        icon: AudioService.micMuted ? "mic_off" : "mic"
                        label: LocaleService.t("quick.mic", "Microphone")
                        subLabel: AudioService.micMuted ? LocaleService.t("quick.muted", "Muted") : LocaleService.t("quick.live", "Live")
                        active: !AudioService.micMuted
                        iconSize: 17
                        onToggled: AudioService.toggleMicMute()
                    }

                    QuickToggle {
                        visible: AppearanceService.isTileOn("airplane")
                        Layout.fillWidth: true
                        icon: root.airplane ? "airplanemode_active" : "airplanemode_inactive"
                        label: LocaleService.t("quick.airplane", "Airplane")
                        subLabel: root.airplane ? LocaleService.t("quick.radios_off", "Radios off") : LocaleService.t("quick.off", "Off")
                        active: root.airplane
                        iconSize: 17
                        onToggled: root.toggleAirplane()
                    }

                    QuickToggle {
                        visible: AppearanceService.isTileOn("record")
                        Layout.fillWidth: true
                        icon: root.recording ? "stop_circle" : "videocam"
                        label: LocaleService.t("quick.record", "Record")
                        subLabel: root.recording ? LocaleService.t("quick.recording", "Recording") : LocaleService.t("quick.screen", "Screen")
                        active: root.recording
                        iconSize: 17
                        onToggled: root.toggleRecording()
                    }

                    QuickToggle {
                        visible: AppearanceService.isTileOn("theme")
                        Layout.fillWidth: true
                        icon: AppearanceService.colorScheme === "light" ? "light_mode" : "dark_mode"
                        label: LocaleService.t("quick.theme", "Theme")
                        subLabel: AppearanceService.colorScheme === "light" ? LocaleService.t("quick.light", "Light") : LocaleService.t("quick.dark", "Dark")
                        active: AppearanceService.colorScheme === "light"
                        iconSize: 17
                        onToggled: root.toggleTheme()
                    }

                    QuickToggle {
                        visible: AppearanceService.isTileOn("wallpaper")
                        Layout.fillWidth: true
                        icon: "wallpaper"
                        label: LocaleService.t("quick.wallpapers", "Wallpapers")
                        subLabel: LocaleService.t("quick.picker", "Picker")
                        active: false
                        iconSize: 17
                        onToggled: root.openWallpapers()
                    }

                    QuickToggle {
                        visible: AppearanceService.isTileOn("tasks")
                        Layout.fillWidth: true
                        icon: "checklist"
                        label: LocaleService.t("quick.tasks", "Tasks")
                        subLabel: TaskService.overdueCount > 0
                            ? LocaleService.t("quick.overdue_count", "%1 overdue").replace("%1", TaskService.overdueCount)
                            : (TaskService.openCount > 0
                               ? LocaleService.t("quick.open_count", "%1 open").replace("%1", TaskService.openCount)
                               : LocaleService.t("quick.all_clear", "All clear"))
                        active: TaskService.overdueCount > 0
                        iconSize: 17
                        onToggled: { root.close(); TaskService.panelOpen = true; }
                    }

                    QuickToggle {
                        visible: AppearanceService.isTileOn("lock")
                        Layout.fillWidth: true
                        icon: "lock"
                        label: LocaleService.t("quick.lock", "Lock")
                        subLabel: LocaleService.t("quick.screen", "Screen")
                        active: false
                        iconSize: 17
                        onToggled: root.session("lock")
                    }

                    // The way in and out of the set above. Last, because it is
                    // the one thing here you touch once and forget.
                    QuickToggle {
                        Layout.fillWidth: true
                        icon: "tune"
                        label: LocaleService.t("quick.customize", "Настроить")
                        subLabel: LocaleService.t("quick.shown_count", "%1 включено").arg(AppearanceService.quickTiles.length + 2)
                        active: false
                        iconSize: 17
                        onToggled: root.showSubpage("customize")
                    }
                }

                // Spacing
                Item { Layout.preferredHeight: 2 }

                // Sliders Section: Display, Sound, Microphone (Clamped to 100% max)
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: -10
                    spacing: 10

                    // 1. Display Brightness
                    SliderControl {
                        Layout.fillWidth: true
                        label: LocaleService.t("quick.brightness", "Display Brightness")
                        enabled: BrightnessService.ready
                        icon: "brightness_6"
                        value: BrightnessService.screenBrightness
                        minValue: 0.0
                        maxValue: 1.0
                        iconInteractive: false
                        onMoved: (val) => BrightnessService.setScreenBrightness(val)
                    }

                    // 2. Sound Volume (Strictly 0.0 to 1.0 = 0% to 100%)
                    //
                    // Clicking "Sound Output" opens the device list. The device
                    // used to be spelled out in a row of its own under the
                    // slider -- "Raptor Lake-P/U/H cAVS Speaker" -- which is a
                    // line of chipset trivia taking permanent space to tell you
                    // something you already know.
                    SliderControl {
                        Layout.fillWidth: true
                        label: LocaleService.t("quick.sound_output", "Sound Output") + " · 200% max"
                        icon: AudioService.muted ? "volume_off" : "volume_up"
                        value: AudioService.volume
                        minValue: 0.0
                        maxValue: 2.0
                        isMuted: AudioService.muted
                        labelExpandable: AudioService.availableSinks.length > 1
                        labelExpanded: root.sinksOpen
                        onLabelClicked: root.sinksOpen = !root.sinksOpen
                        onMoved: (val) => AudioService.setVolume(val)
                        onIconClicked: AudioService.toggleMute()
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        visible: root.sinksOpen && AudioService.availableSinks.length > 1
                        spacing: 2

                        Repeater {
                            model: AudioService.availableSinks

                            Rectangle {
                                id: sinkRow
                                required property var modelData
                                readonly property bool current: AudioService.sink
                                    && (String(modelData.name) === String(AudioService.sink.name)
                                        || (modelData.id !== undefined && AudioService.sink.id !== undefined && modelData.id === AudioService.sink.id))

                                Layout.fillWidth: true
                                implicitHeight: 28
                                radius: AppearanceService.rounding.medium
                                color: sinkRow.current ? Qt.alpha(AppearanceService.colPrimary, 0.16)
                                     : sinkHover.hovered ? Qt.alpha(AppearanceService.colOnSurface, 0.08)
                                     : "transparent"
                                border.width: sinkRow.current ? 1 : 0
                                border.color: sinkRow.current ? AppearanceService.colPrimary : "transparent"
                                Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    spacing: 8

                                    StyledText {
                                        Layout.fillWidth: true
                                        text: modelData.description || modelData.name
                                        font.pixelSize: AppearanceService.fontSize.small
                                        color: sinkRow.current ? AppearanceService.colOnSurface
                                                               : AppearanceService.colOnSurfaceVariant
                                        elide: Text.ElideRight
                                    }
                                }

                                HoverHandler { id: sinkHover; cursorShape: Qt.PointingHandCursor }
                                TapHandler { onTapped: AudioService.setDefaultSink(modelData.id || modelData.name) }
                            }
                        }
                    }

                    // 3. Microphone Volume (Strictly 0.0 to 1.0 = 0% to 100%)
                    SliderControl {
                        Layout.fillWidth: true
                        label: LocaleService.t("quick.mic_input", "Microphone Input")
                        icon: AudioService.micMuted ? "mic_off" : "mic"
                        value: AudioService.micVolume
                        minValue: 0.0
                        maxValue: 1.0
                        isMuted: AudioService.micMuted
                        labelExpandable: AudioService.availableSources.length > 1
                        labelExpanded: root.sourcesOpen
                        onLabelClicked: root.sourcesOpen = !root.sourcesOpen
                        onMoved: (val) => AudioService.setMicVolume(val)
                        onIconClicked: AudioService.toggleMicMute()
                    }

                    // The inputs, on the same terms as the outputs above.
                    ColumnLayout {
                        Layout.fillWidth: true
                        visible: root.sourcesOpen && AudioService.availableSources.length > 1
                        spacing: 2

                        Repeater {
                            model: AudioService.availableSources

                            Rectangle {
                                id: sourceRow
                                required property var modelData
                                readonly property bool current: AudioService.source
                                    && (String(modelData.name) === String(AudioService.source.name)
                                        || (modelData.id !== undefined && AudioService.source.id !== undefined && modelData.id === AudioService.source.id))

                                Layout.fillWidth: true
                                implicitHeight: 28
                                radius: AppearanceService.rounding.medium
                                color: sourceRow.current ? Qt.alpha(AppearanceService.colPrimary, 0.16)
                                     : sourceHover.hovered ? Qt.alpha(AppearanceService.colOnSurface, 0.08)
                                     : "transparent"
                                border.width: sourceRow.current ? 1 : 0
                                border.color: sourceRow.current ? AppearanceService.colPrimary : "transparent"
                                Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 10
                                    spacing: 8

                                    StyledText {
                                        Layout.fillWidth: true
                                        text: sourceRow.modelData.description || sourceRow.modelData.name
                                        font.pixelSize: AppearanceService.fontSize.small
                                        color: sourceRow.current ? AppearanceService.colOnSurface
                                                                 : AppearanceService.colOnSurfaceVariant
                                        elide: Text.ElideRight
                                    }
                                }

                                HoverHandler { id: sourceHover; cursorShape: Qt.PointingHandCursor }
                                TapHandler { onTapped: AudioService.setDefaultSource(sourceRow.modelData.id || sourceRow.modelData.name) }
                            }
                        }
                    }
                }

                // The performance gauges used to sit here, between the sliders
                // and the notifications. They are a readout, not a control, and
                // this panel is for things you came to change -- so below the
                // microphone the panel now goes straight to what is waiting.

                NotificationsCard {
                    id: notifCard
                    Layout.fillWidth: true
                    Layout.topMargin: 2
                    // A floor, not a fill. Stretching the last card to the
                    // bottom means sizing it from a number its own height is
                    // part of, and every way of writing that is a loop the
                    // layout re-solves every frame -- it cost half a core.
                    // Given some presence of its own, the column ends where
                    // its content ends and looks deliberate doing it. With the
                    // empty-state line gone, the floor is the header plus the
                    // tab switch: an empty card is now that switch, not a pill
                    // marooned in 60 px of nothing.
                    Layout.minimumHeight: 84

                    // Потолок списка считается от экрана, а не выбран числом:
                    // на 1080 это около четырёх строк, на большом мониторе —
                    // больше. От числа уведомлений он не зависит, поэтому
                    // никакой петли в раскладке тут нет.
                    // Это теперь пол, а не потолок: если над карточкой места
                    // почти не осталось, список всё равно не ужмётся ниже
                    // трёх строк, и прокрутится вся панель.
                    listMaxHeight: 170
                    // Всё от верха карточки до низа окна прокрутки, минус
                    // нижний отступ содержимого (те же 24, что в contentHeight).
                    // notifCard.y зависит только от того, что стоит выше, а
                    // высота окна прокрутки — только от экрана.
                    availableHeight: mainScroll.height - notifCard.y - 24
                }
            }
            }

            // ── Subpages (Network & Bluetooth) ──────────────────────────────
            NetworkSubpage {
                id: networkView
                anchors.fill: parent
                visible: root.activeSubpage === "network"
                onBackRequested: root.backToMain()
            }

            CustomizeSubpage {
                anchors.fill: parent
                visible: root.activeSubpage === "customize"
                onBackRequested: root.backToMain()
            }

            BluetoothSubpage {
                id: bluetoothView
                anchors.fill: parent
                visible: root.activeSubpage === "bluetooth"
                onBackRequested: root.backToMain()
            }
        }
    }
}
