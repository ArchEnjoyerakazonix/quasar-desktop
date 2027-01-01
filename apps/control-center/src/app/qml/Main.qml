import QtQuick
import QtQuick.Controls.Basic
import Quasar.App
import Quasar.Core

ApplicationWindow {
    id: window

    // Size, and optionally the page, survive a restart.
    SettingsValue { id: savedWidth;  path: "appearance.controlCenter.windowWidth" }
    SettingsValue { id: savedHeight; path: "appearance.controlCenter.windowHeight" }
    SettingsValue { id: rememberPage; path: "appearance.controlCenter.rememberPage" }
    SettingsValue { id: lastPage;    path: "appearance.controlCenter.lastPage" }

    width: savedWidth.value || 1180
    height: savedHeight.value || 780
    minimumWidth: 480          // must stay usable as a small floating window
    minimumHeight: 400
    visible: true
    title: qsTr("Settings")
    color: Theme.surface

    palette.window: Theme.surface
    palette.windowText: Theme.onSurfaceColor
    palette.base: Theme.surfaceContainer
    palette.text: Theme.onSurfaceColor
    palette.button: Theme.surfaceContainer
    palette.buttonText: Theme.onSurfaceColor
    palette.placeholderText: Theme.outline
    palette.highlight: Theme.primary
    palette.highlightedText: Theme.onPrimaryColor

    font.family: Theme.fontFamily
    font.pixelSize: Theme.fsBody

    AdaptiveLayout {
        id: layout
        anchors.fill: parent
        onCloseRequested: window.close()
    }

    // Subtle specular optical rim in Liquid Glass mode
    Rectangle {
        anchors.fill: parent
        visible: Theme.isLiquidGlass
        z: 999
        color: "transparent"
        radius: Theme.cornerRadius
        border.width: 1
        border.color: Theme.dark ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(1, 1, 1, 0.75)

        Rectangle {
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 1
            height: 1
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.25; color: Qt.rgba(1, 1, 1, Theme.dark ? 0.38 : 0.85) }
                GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, Theme.dark ? 0.18 : 0.55) }
                GradientStop { position: 0.75; color: Qt.rgba(1, 1, 1, Theme.dark ? 0.38 : 0.85) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }
    }

    // Undo affordance for instant-apply writes (P3).
    Snackbar { }

    // Debounced so dragging the window edge is one write, not hundreds.
    Timer {
        id: geometryWriter
        interval: 700
        onTriggered: Settings.remember({
            "appearance.controlCenter.windowWidth": window.width,
            "appearance.controlCenter.windowHeight": window.height
        })
    }
    onWidthChanged: if (window.visibility === Window.Windowed) geometryWriter.restart()
    onHeightChanged: if (window.visibility === Window.Windowed) geometryWriter.restart()

    Connections {
        target: Nav
        function onNavigated(pageId) {
            if (rememberPage.value !== false)
                Settings.remember({ "appearance.controlCenter.lastPage": pageId })
        }
    }

    Component.onCompleted: {
        // A deep link on the command line wins over the remembered page.
        if (rememberPage.value !== false && Nav.currentPageId === "home"
                && lastPage.value && lastPage.value !== "home")
            Nav.navigate(lastPage.value)
    }

    // Keyboard-first navigation
    Shortcut { sequences: [StandardKey.Find, "/"];     onActivated: layout.focusSearch() }
    Shortcut { sequences: ["Alt+Left"];  enabled: Nav.canGoBack;    onActivated: Nav.back() }
    Shortcut { sequences: ["Ctrl+W"]; onActivated: window.close() }
    Shortcut { sequences: ["Alt+Right"]; enabled: Nav.canGoForward; onActivated: Nav.forward() }
    Shortcut { sequence: "Ctrl+Shift+D"; onActivated: Theme.toggleDark() }        // dev affordance
    Shortcut { sequence: "Ctrl+Shift+M"; onActivated: Theme.setReduceMotion(!Theme.reduceMotion) }
}
