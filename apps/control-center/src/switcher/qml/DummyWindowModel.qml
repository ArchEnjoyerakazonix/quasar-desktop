import QtQuick

// Synthetic windows for previews (approved).
//
// Capturing real windows inside the settings app would mean the settings app
// appearing in its own preview, recursively, and would make previews depend on
// what happens to be running. Six believable fakes are predictable, instant,
// and identical on every machine -- including in screenshots and docs.
ListModel {
    id: model

    ListElement {
        appId: "firefox"; title: "Quasar \u2014 Mozilla Firefox"
        workspace: 1; minimized: false; thumbnail: ""
    }
    ListElement {
        appId: "kitty"; title: "vercel@quasar: ~/src"
        workspace: 1; minimized: false; thumbnail: ""
    }
    ListElement {
        appId: "code"; title: "SwitcherView.qml \u2014 quasar-control-center"
        workspace: 1; minimized: false; thumbnail: ""
    }
    ListElement {
        appId: "nautilus"; title: "Pictures/Wallpapers"
        workspace: 2; minimized: false; thumbnail: ""
    }
    ListElement {
        appId: "spotify"; title: "Boards of Canada \u2014 Dayvan Cowboy"
        workspace: 2; minimized: true; thumbnail: ""
    }
    ListElement {
        appId: "signal"; title: "Signal"
        workspace: 3; minimized: false; thumbnail: ""
    }

    // Lets a preview caption say "3 windows" without the host reimplementing
    // the scope rules.
    function visibleCount(scope) {
        if (scope === "allWorkspaces")
            return count
        let n = 0
        for (let i = 0; i < count; ++i) {
            if (get(i).workspace === 1)
                ++n
        }
        return n
    }
}
