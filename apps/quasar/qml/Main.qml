import QtQuick
import QtQuick.Window
import com.quasar.launcher 1.0

Window {
    id: root
    visible: false
    color: "transparent"
    flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint

    // The window covers the full screen so that the transparent overlay
    // outside the launcher panel can catch mouse clicks and close it.
    // The actual panel dimensions come from ThemeManager as before.
    width: screen ? screen.width : ThemeManager.windowWidth
    height: screen ? screen.height : ThemeManager.windowHeight

    property bool previewMode: false

    onActiveChanged: {
        if (!active && visible && !previewMode) {
            root.hide()
        }
    }

    function onOpened() {
        previewMode = false
        searchBar.forceActiveFocus()
        fuzzyMatcher.query = ""
        searchBar.text = ""
        if (typeof windowSwitcher !== "undefined") {
            windowSwitcher.getOpenWindows()
        }
    }

    function hideAfterLaunch(appExec) {
        // Launching the theme selector keeps the launcher visible as the
        // live-preview canvas; focus loss to the selector overlay must not
        // close it.
        if (appExec === "__preview__") {
            previewMode = true
            return
        }
        root.hide()
    }

    // Press Escape to hide the window
    Shortcut {
        sequence: "Escape"
        onActivated: root.hide()
    }

    // Transparent fullscreen overlay — clicking anywhere outside the panel
    // dismisses the launcher.
    MouseArea {
        anchors.fill: parent
        z: 0
        acceptedButtons: Qt.AllButtons
        onClicked: function(mouse) {
            if (!previewMode)
                root.hide()
        }
    }

    // Main launcher panel (compact floating box), centered on screen.
    Rectangle {
        id: container
        width: ThemeManager.windowWidth
        height: ThemeManager.windowHeight
        anchors.centerIn: parent
        z: 1
        radius: ThemeManager.liquidGlass ? 24 : ThemeManager.borderRadius

        color: ThemeManager.liquidGlass
            ? (ThemeManager.darkScheme ? Qt.rgba(0.08, 0.11, 0.17, 0.44) : Qt.rgba(0.94, 0.97, 1.0, 0.58))
            : Qt.alpha(ThemeManager.backgroundColor, ThemeManager.bgOpacity)
        border.color: ThemeManager.liquidGlass
            ? (ThemeManager.darkScheme ? Qt.rgba(1, 1, 1, 0.34) : Qt.rgba(1, 1, 1, 0.85))
            : ThemeManager.borderColor
        border.width: ThemeManager.liquidGlass ? 1 : ThemeManager.borderWidth
        clip: true

        // Liquid Glass optical sheen + 1px top specular highlight
        Rectangle {
            visible: ThemeManager.liquidGlass
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: Math.round(parent.height * 0.42)
            radius: parent.radius
            bottomLeftRadius: 0
            bottomRightRadius: 0
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, ThemeManager.darkScheme ? 0.16 : 0.34) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }
        Rectangle {
            visible: ThemeManager.liquidGlass
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.topMargin: 1
            anchors.leftMargin: 18
            anchors.rightMargin: 18
            height: 1
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.25; color: Qt.rgba(1, 1, 1, 0.58) }
                GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0.28) }
                GradientStop { position: 0.75; color: Qt.rgba(1, 1, 1, 0.58) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        // Subtle appear animation: the panel slides/fades in on every open
        opacity: root.visible ? 1 : 0
        scale: root.visible ? 1 : 0.96

        Behavior on opacity {
            NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
        }
        Behavior on scale {
            NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
        }

        // Eat clicks inside the panel so they don't reach the overlay below.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onClicked: function(mouse) { mouse.accepted = true }
        }

        Column {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 10

            SearchBar {
                id: searchBar
                width: parent.width

                onTextChanged: {
                    fuzzyMatcher.query = text
                }

                onDownPressed: {
                    if (appList.visible) appList.moveDown()
                    else if (appGrid.visible) appGrid.moveDown()
                }

                onUpPressed: {
                    if (appList.visible) appList.moveUp()
                    else if (appGrid.visible) appGrid.moveUp()
                }

                onLeftPressed: {
                    if (appList.visible) appList.moveLeft()
                    else if (appGrid.visible) appGrid.moveLeft()
                }

                onRightPressed: {
                    if (appList.visible) appList.moveRight()
                    else if (appGrid.visible) appGrid.moveRight()
                }

                onReturnPressed: {
                    if (appList.visible) appList.handleReturn()
                    else if (appGrid.visible) appGrid.handleReturn()
                }

            }

            // Rofi Vertical List View
            AppList {
                id: appList
                width: parent.width
                height: parent.height - searchBar.height - parent.spacing
                query: searchBar.text
                visible: ThemeManager.layoutMode === "list" || ThemeManager.layoutMode === "compact"

                onRequestSearchFocus: {
                    searchBar.forceActiveFocus()
                }

                onRequestQuery: function(text) {
                    searchBar.text = text
                    searchBar.forceActiveFocus()
                }

                onLaunchApp: function(appExec, appId) {
                    hideAfterLaunch(appExec)
                    appIndexer.launch(appExec)
                    frecencyRanker.recordLaunch(appId)
                }
            }

            // Grid View
            AppGrid {
                id: appGrid
                width: parent.width
                height: parent.height - searchBar.height - parent.spacing
                query: searchBar.text
                visible: ThemeManager.layoutMode === "grid"

                onRequestSearchFocus: {
                    searchBar.forceActiveFocus()
                }

                onRequestQuery: function(text) {
                    searchBar.text = text
                    searchBar.forceActiveFocus()
                }

                onLaunchApp: function(appExec, appId) {
                    hideAfterLaunch(appExec)
                    appIndexer.launch(appExec)
                    frecencyRanker.recordLaunch(appId)
                }
            }
        }
    }
}
