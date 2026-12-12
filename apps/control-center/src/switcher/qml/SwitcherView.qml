import QtQuick

// The switcher shell: scrim, style routing, keyboard handling, signals.
//
// Hosts do not talk to the individual styles. They give this view a config and
// a model and listen for activated()/cancelled(). Swapping style at runtime is
// a cross-fade between two Loaders, not a rebuild of the host.
FocusScope {
    id: root

    property var config: null
    property var model: null
    property int currentIndex: 0

    // Preview mode: no key handling, no closing, and a gentle idle drift so a
    // settings page shows motion without the user touching anything.
    property bool preview: false

    signal activated(int index)
    signal cancelled()
    signal closeRequested(int index)

    readonly property int itemCount: model ? (model.count !== undefined ? model.count : 0) : 0

    focus: !preview

    function next() {
        if (itemCount === 0)
            return
        const wrap = config ? config.wrapAround : true
        currentIndex = wrap ? (currentIndex + 1) % itemCount
                            : Math.min(currentIndex + 1, itemCount - 1)
    }

    function previous() {
        if (itemCount === 0)
            return
        const wrap = config ? config.wrapAround : true
        currentIndex = wrap ? (currentIndex - 1 + itemCount) % itemCount
                            : Math.max(currentIndex - 1, 0)
    }

    // A style that lays windows out in rows says how wide a row is, so Up and
    // Down can walk columns instead of repeating Tab. Styles that are a single
    // line -- the isometric arc -- leave it at 1 and keep the old behaviour.
    readonly property int columnCount:
        (styleLoader.item && styleLoader.item.columnCount !== undefined)
            ? Math.max(1, styleLoader.item.columnCount) : 1

    function rowDown() {
        if (columnCount <= 1) {
            next()
            return
        }
        currentIndex = Math.min(currentIndex + columnCount, itemCount - 1)
    }

    function rowUp() {
        if (columnCount <= 1) {
            previous()
            return
        }
        currentIndex = Math.max(currentIndex - columnCount, 0)
    }

    function activate() {
        if (itemCount > 0)
            root.activated(currentIndex)
    }

    // ---- background dim -----------------------------------------------------
    Rectangle {
        anchors.fill: parent
        color: "black"
        opacity: (config && config.dimBackground) ? config.backgroundDim : 0

        Behavior on opacity {
            NumberAnimation { duration: config ? config.durMedium : 220 }
        }
    }

    // ---- style routing -------------------------------------------------------
    Loader {
        id: styleLoader

        anchors.fill: parent
        sourceComponent: {
            switch (config ? config.style : "isometric3d") {
            case "windows": return windowsComponent
            case "gnome":   return gnomeComponent
            default:        return isometricComponent
            }
        }

        // Cross-fade on style change: switching styles in the settings page
        // should look like a transition, not a flicker.
        onSourceComponentChanged: {
            if (config && !config.reduceMotion)
                fadeIn.restart()
        }

        NumberAnimation {
            id: fadeIn
            target: styleLoader
            property: "opacity"
            from: 0.0
            to: 1.0
            duration: config ? config.durMedium : 220
            easing.type: Easing.OutCubic
        }
    }

    Component {
        id: isometricComponent
        IsometricSwitcher {
            config: root.config
            model: root.model
            currentIndex: root.currentIndex
            onRequestIndex: index => root.currentIndex = index
            onRequestActivate: index => root.activated(index)
        }
    }

    Component {
        id: gnomeComponent
        GnomeSwitcher {
            config: root.config
            model: root.model
            currentIndex: root.currentIndex
            onRequestIndex: index => root.currentIndex = index
            onRequestActivate: index => root.activated(index)
        }
    }

    Component {
        id: windowsComponent
        WindowsSwitcher {
            config: root.config
            model: root.model
            currentIndex: root.currentIndex
            onRequestIndex: index => root.currentIndex = index
            onRequestActivate: index => root.activated(index)
            onRequestClose: index => root.closeRequested(index)
        }
    }

    // ---- keyboard --------------------------------------------------------
    Keys.onPressed: event => {
        if (root.preview)
            return   // a settings page must never swallow Tab

        switch (event.key) {
        case Qt.Key_Tab:
        case Qt.Key_Right:
            root.next(); event.accepted = true; break
        case Qt.Key_Backtab:
        case Qt.Key_Left:
            root.previous(); event.accepted = true; break
        case Qt.Key_Down:
            root.rowDown(); event.accepted = true; break
        case Qt.Key_Up:
            root.rowUp(); event.accepted = true; break
        case Qt.Key_Home:
            root.currentIndex = 0; event.accepted = true; break
        case Qt.Key_End:
            root.currentIndex = Math.max(0, root.itemCount - 1); event.accepted = true; break
        case Qt.Key_Return:
        case Qt.Key_Enter:
        case Qt.Key_Space:
            root.activate(); event.accepted = true; break
        case Qt.Key_Escape:
            root.cancelled(); event.accepted = true; break
        }
    }

    // Idle drift, preview only. Slow enough to read, off under reduceMotion.
    Timer {
        interval: 2400
        running: root.preview && root.itemCount > 1
                 && !(root.config && root.config.reduceMotion)
        repeat: true
        onTriggered: root.next()
    }
}
