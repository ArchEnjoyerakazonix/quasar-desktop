pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import "../services"

/**
 * Lockscreen.qml — Quickshell ext-session-lock-v1 Wayland Session Lock
 *
 * Automatically binds to LockscreenService.locked.
 * When locked, instantiates a high-fidelity LockSurface on all active displays.
 */
Scope {
    id: root

    WlSessionLock {
        id: sessionLock
        locked: LockscreenService.locked

        onLockedChanged: {
            if (!sessionLock.locked && LockscreenService.locked) {
                LockscreenService.unlock();
            }
        }

        WlSessionLockSurface {
            id: surface
            color: "#000000"

            LockSurface {
                anchors.fill: parent
                screenInfo: surface.screen
            }
        }
    }
}
