import QtQuick
import QtQuick.Layouts
import Quasar.App
import Quasar.Core

/*
 * GamesPage.qml — игровая оснастка машины.
 *
 * Здесь нет ни одной настройки, которую никто не читает. GameMode берёт свои
 * значения из ~/.config/gamemode.ini — туда и пишем; строка запуска
 * копируется в параметры запуска Steam и работает там; всё остальное —
 * факты, спрошенные у системы, а не украшения.
 */
PageScaffold {
    id: page

    Component.onCompleted: GamesModel.refresh()

    // Собранная строка запуска — то, ради чего здесь переключатели: она
    // вставляется в Steam, в «Параметры запуска» игры.
    property bool useGamemode: true
    property bool useMangohud: false
    property bool useGamescope: false
    property int scopeWidth: 1920
    property int scopeHeight: 1080

    readonly property string launchLine: {
        let parts = []
        if (page.useGamemode)
            parts.push("gamemoderun")
        if (page.useMangohud)
            parts.push("mangohud")
        if (page.useGamescope)
            parts.push("gamescope -W " + page.scopeWidth + " -H " + page.scopeHeight + " -f --")
        parts.push("%command%")
        return parts.join(" ")
    }

    /// Пустое значение впереди — «решает GameMode», дальше то, что умеет эта
    /// машина.
    readonly property var governorValues: [""].concat(GamesModel.cpuGovernors)
    readonly property var governorLabels: [qsTr("GameMode's default")]
                                          .concat(GamesModel.cpuGovernors)

    function governorIndex(value) {
        const at = page.governorValues.indexOf(String(value || ""))
        return at >= 0 ? at : 0
    }

    function toolPresent(id) {
        const list = GamesModel.tools
        for (let i = 0; i < list.length; i++) {
            if (list[i].id === id)
                return list[i].present
        }
        return false
    }

    SettingsGroup {
        title: qsTr("What is installed")

        Repeater {
            model: GamesModel.tools

            SettingRow {
                required property var modelData

                symbol: modelData.present ? "check-circle" : "circle-off"
                interactive: false
                heading: modelData.name + (modelData.present ? "" : qsTr("  —  not installed"))
                subtitle: modelData.present
                          ? modelData.hint
                          : modelData.hint + "   •   " + modelData.install
            }
        }
    }

    SettingsGroup {
        title: qsTr("Launch options for Steam")

        SettingRow {
            symbol: "info"
            interactive: false
            heading: qsTr("Built here, pasted into the game's properties")
            subtitle: qsTr("Steam keeps launch options per game, so there is nothing global to switch on. Compose the line here and paste it into Properties → Launch options.")
        }

        SwitchRow {
            symbol: "gauge"
            heading: qsTr("Run under GameMode")
            subtitle: page.toolPresent("gamemode")
                      ? qsTr("Raises the CPU governor and the game's priority while it runs")
                      : qsTr("GameMode is not installed — the line will not work until it is")
            checked: page.useGamemode
            onToggled: page.useGamemode = checked
        }

        SwitchRow {
            symbol: "activity"
            heading: qsTr("Show MangoHud")
            subtitle: page.toolPresent("mangohud")
                      ? qsTr("Framerate, frametimes and temperatures over the game")
                      : qsTr("MangoHud is not installed — the line will not work until it is")
            checked: page.useMangohud
            onToggled: page.useMangohud = checked
        }

        SwitchRow {
            symbol: "monitor"
            heading: qsTr("Run inside gamescope")
            subtitle: page.toolPresent("gamescope")
                      ? qsTr("A micro-compositor with its own resolution, fullscreen and upscaling")
                      : qsTr("gamescope is not installed — the line will not work until it is")
            checked: page.useGamescope
            onToggled: page.useGamescope = checked
        }

        ComboBoxRow {
            visible: page.useGamescope
            symbol: "maximize"
            heading: qsTr("gamescope resolution")
            subtitle: qsTr("What the game is rendered at before it is scaled to the screen")
            model: ["1920 × 1080", "2560 × 1440", "1600 × 900", "1280 × 720"]
            currentIndex: {
                if (page.scopeWidth === 2560) return 1
                if (page.scopeWidth === 1600) return 2
                if (page.scopeWidth === 1280) return 3
                return 0
            }
            onActivated: index => {
                const sizes = [[1920, 1080], [2560, 1440], [1600, 900], [1280, 720]]
                page.scopeWidth = sizes[index][0]
                page.scopeHeight = sizes[index][1]
            }
        }

        ValueRow {
            symbol: "terminal"
            heading: qsTr("Launch options")
            subtitle: qsTr("Copy this into the game's launch options")
            valueText: page.launchLine
            copyable: true
        }
    }

    SettingsGroup {
        title: qsTr("GameMode")

        SettingRow {
            symbol: "file-cog"
            interactive: false
            heading: qsTr("Written to %1").arg(GamesModel.gamemodeConfigPath)
            subtitle: qsTr("GameMode reads this file itself. An empty field means the key is absent and GameMode's own default applies — which is not the same as zero.")
        }

        // Список регуляторов спрошен у ядра. Предлагать чужой значит записать
        // в конфиг то, чего этот процессор не умеет: здесь их два, а не три,
        // и schedutil, который тут стоял раньше, был выдумкой.
        ComboBoxRow {
            symbol: "cpu"
            heading: qsTr("CPU governor while a game runs")
            subtitle: qsTr("Restored to the previous one when the game exits. This processor offers: %1")
                      .arg(GamesModel.cpuGovernors.join(", "))
            model: page.governorLabels
            currentIndex: page.governorIndex(GamesModel.gamemodeValue("general", "desiredgov"))
            onActivated: index => GamesModel.setGamemodeValue(
                "general", "desiredgov", page.governorValues[index])
        }

        ComboBoxRow {
            symbol: "gpu"
            heading: qsTr("Integrated GPU governor")
            subtitle: qsTr("This machine renders on Intel graphics, so this is the one that matters here")
            model: page.governorLabels
            currentIndex: page.governorIndex(GamesModel.gamemodeValue("general", "igpu_desiredgov"))
            onActivated: index => GamesModel.setGamemodeValue(
                "general", "igpu_desiredgov", page.governorValues[index])
        }

        SwitchRow {
            symbol: "eye-off"
            heading: qsTr("Keep the screen awake")
            subtitle: qsTr("A controller is not a keyboard, and the screensaver does not know that")
            checked: GamesModel.gamemodeValue("general", "inhibit_screensaver") !== "0"
            onToggled: GamesModel.setGamemodeValue("general", "inhibit_screensaver",
                                                   checked ? "1" : "0")
        }

        SliderRow {
            symbol: "arrow-up-narrow-wide"
            heading: qsTr("Priority boost")
            subtitle: qsTr("How much nicer the scheduler is to the game (renice %1)")
                      .arg(GamesModel.gamemodeValue("general", "renice") || qsTr("default"))
            value: Number(GamesModel.gamemodeValue("general", "renice")) || 0
            from: 0
            to: 19
            stepSize: 1
            onMoved: GamesModel.setGamemodeValue("general", "renice",
                                                 value > 0 ? String(value) : "")
        }
    }

    SettingsGroup {
        visible: GamesModel.steamPresent
        title: qsTr("Steam and Proton")

        SettingRow {
            symbol: "library"
            interactive: false
            heading: qsTr("%n game(s) installed", "", GamesModel.installedGames)
            // Среды выполнения и сборки Proton живут там же и раньше считались
            // играми. Теперь они названы отдельно, а не спрятаны в общем числе.
            subtitle: qsTr("%1   •   plus %2 runtimes and Proton builds")
                      .arg(GamesModel.steamRoot).arg(GamesModel.installedTools)
        }

        SettingRow {
            symbol: "wine"
            interactive: false
            heading: qsTr("Proton builds")
            subtitle: GamesModel.protonVersions.length > 0
                      ? GamesModel.protonVersions.join("   •   ")
                      : qsTr("None under this library")
        }

        SettingRow {
            symbol: "database"
            heading: qsTr("Windows prefixes take %1").arg(GamesModel.compatDataSize)
            subtitle: qsTr("One prefix per game, kept after the game is removed. Deleting a prefix loses that game's saves unless they are in the cloud, so this only opens the folder.")

            trailing: GfButton {
                text: qsTr("Open")
                onClicked: GamesModel.openPath(GamesModel.compatDataPath)
            }
        }
    }
}
