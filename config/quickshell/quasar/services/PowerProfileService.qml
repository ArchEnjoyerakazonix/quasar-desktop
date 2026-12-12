pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

/**
 * PowerProfileService.qml — System Power Profile Management
 */
Singleton {
    id: root

    property string currentProfile: "balanced"
    readonly property bool isPerformance: currentProfile === "performance"
    readonly property bool isSaver: currentProfile === "power-saver"

    Process {
        id: reader
        command: ["powerprofilesctl", "get"]
        stdout: SplitParser {
            onRead: data => {
                const trimmed = data.trim();
                if (trimmed.length > 0) root.currentProfile = trimmed;
            }
        }
    }

    function refresh() {
        if (!reader.running) reader.running = true;
    }

    function setProfile(name: string) {
        Quickshell.execDetached(["powerprofilesctl", "set", name]);
        root.currentProfile = name;
        echoTimer.restart();
    }

    function cycleNext() {
        if (root.currentProfile === "balanced") {
            setProfile("performance");
        } else if (root.currentProfile === "performance") {
            setProfile("power-saver");
        } else {
            setProfile("balanced");
        }
    }

    function togglePerformance() {
        if (root.currentProfile === "performance") {
            setProfile("balanced");
        } else {
            setProfile("performance");
        }
    }

    Timer { id: echoTimer; interval: 300; onTriggered: root.refresh() }

    Component.onCompleted: root.refresh()
}
