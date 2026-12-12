pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import "../services"
import "../widgets"

/**
 * ToggleRail.qml — ряд голых значков.
 *
 * Не плитки с подписями, как в правой панели: там тумблер — главное на экране,
 * и ему нужна подпись. Здесь он вспомогательный, а место занимает содержимое
 * выше, поэтому значок и кружок под ним, без слов. Состояние читается цветом:
 * включённый берёт акцент, выключенный — приглушённый contour.
 */
RowLayout {
    id: root

    spacing: 10

    /// Модель — просто список имён, и она неподвижна.
    ///
    /// Раньше каждый элемент был объектом со значениями прямо внутри:
    /// { glyph: "wifi", on: NetworkService.wifiEnabled, act: "wifi" }. Весь
    /// массив был одной привязкой поверх восьми живых свойств, поэтому стоило
    /// тронуть микрофон, тему, wi-fi или что угодно ещё — массив пересобирался
    /// целиком, а Repeater сносил и заново создавал все восемь делегатов.
    ///
    /// Это не только лишняя работа. Оболочка падала именно там: в разборе
    /// аварии стоит создание делегата и запись var-свойства modelData из
    /// QVariantMap. Теперь модель не меняется никогда, а состояние и значок
    /// каждая кнопка считает сама, обычными привязками.
    readonly property var acts: ["wifi", "bt", "dnd", "night", "awake",
                                 "mic", "theme", "lock"]

    function glyphFor(what: string): string {
        switch (what) {
        case "wifi":  return "wifi";
        case "bt":    return "bluetooth";
        case "dnd":   return "do_not_disturb_on";
        case "night": return "nightlight";
        case "awake": return "coffee";
        // Значок следует состоянию: горящая кнопка во всём рельсе означает
        // «названное ею включено», и микрофон не исключение. Раньше значок был
        // всегда mic_off, а кнопка горела при заглушённом — со стороны это
        // читалось как «микрофон включён» ровно тогда, когда он выключен.
        case "mic":   return AudioService.micMuted ? "mic_off" : "mic";
        // Показываем тему, которая стоит сейчас, а не ту, что включится.
        case "theme": return AppearanceService.colorScheme === "light"
                           ? "light_mode" : "dark_mode";
        case "lock":  return "lock";
        }
        return "";
    }

    function isOn(what: string): bool {
        switch (what) {
        case "wifi":  return NetworkService.wifiEnabled;
        case "bt":    return BluetoothService.powered;
        case "dnd":   return GlobalService.dndEnabled;
        case "night": return DesktopToggles.nightLight;
        case "awake": return DesktopToggles.keepAwake;
        case "mic":   return !AudioService.micMuted;
        case "theme": return AppearanceService.colorScheme === "dark";
        }
        return false;   // замок — действие, а не состояние
    }

    Repeater {
        model: root.acts

        delegate: Rectangle {
            id: cell
            required property string modelData

            readonly property bool on: root.isOn(cell.modelData)

            Layout.preferredWidth: 46
            Layout.preferredHeight: 46
            radius: height / 2
            color: cell.on ? AppearanceService.colPrimaryContainer
                           : (hover.hovered ? AppearanceService.colSurfaceContainerHighest
                                            : AppearanceService.colSurfaceContainerHigh)

            MaterialSymbol {
                anchors.centerIn: parent
                text: root.glyphFor(cell.modelData)
                iconSize: 21
                color: cell.on ? AppearanceService.colOnPrimaryContainer
                               : AppearanceService.colOnSurfaceVariant
            }

            HoverHandler { id: hover }
            TapHandler { onTapped: root.run(cell.modelData) }

            Behavior on color { ColorAnimation { duration: 140 } }
        }
    }

    function run(what: string): void {
        switch (what) {
        case "wifi":  NetworkService.toggleWifi(); break;
        case "bt":    BluetoothService.togglePower(); break;
        case "dnd":   GlobalService.toggleDnd(); break;
        case "night": DesktopToggles.toggleNightLight(); break;
        case "awake": DesktopToggles.toggleKeepAwake(); break;
        case "mic":   AudioService.toggleMicMute(); break;
        case "theme": DesktopToggles.toggleTheme(); break;
        case "lock":  GlobalService.closeLeftCenter(); LockscreenService.lock(); break;
        }
    }
}
