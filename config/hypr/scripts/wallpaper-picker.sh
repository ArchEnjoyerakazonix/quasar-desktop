#!/usr/bin/env bash
# Открывает тот переключатель обоев, который выбран в
# Control Center → Personalization → Wallpaper Hub.
#
# Бинд Super+W указывает сюда и не меняется: переключение живёт в настройках,
# а не в keybinds.lua. Значение читается при каждом запуске, так что выбор
# вступает в силу сразу, без перезагрузки Hyprland.

set -u

SETTINGS="$HOME/.config/quasar/settings.json"

QML_BIN="$HOME/Projects/wallpaper-hub/qml-switcher/quickswitcher"

ELECTRON_DIR="$HOME/Projects/wallpaper-hub"
ELECTRON_BIN="$ELECTRON_DIR/node_modules/.bin/electron"

hub="quickswitcher"
if [ -r "$SETTINGS" ]; then
    value="$(jq -r '.desktop.wallpaperHub // empty' "$SETTINGS" 2>/dev/null)"
    case "$value" in
        qml|quickswitcher) hub="$value" ;;
    esac
fi

# Выбран QML-переключатель, но его нет — молча ничего не открыть хуже, чем
# открыть привычное.
if [ "$hub" = "qml" ] && [ ! -x "$QML_BIN" ]; then
    notify-send "Wallpaper Hub" "QML-переключатель не найден, открываю Electron" 2>/dev/null || true
    hub="quickswitcher"
fi

if [ "$hub" = "qml" ]; then
    # У него собственный toggle: повторный вызов сам закрывает открытое окно
    # через IPC. Убивать его снаружи не нужно и вредно — потеряется состояние.
    exec "$QML_BIN"
fi

# Второй раз по Super+W — это «закрыть», а не «открыть ещё один».
# Шаблон — полный путь к бинарю, а не "electron.*wallpaper-hub": тот ловил
# любой процесс, у которого эти слова просто встретились в командной строке,
# включая редактор с открытым файлом проекта.
pkill -f "^$ELECTRON_BIN " 2>/dev/null
killed=$?

# Переключаясь на Electron, гасим QML-окно, если оно осталось открытым.
pkill -f "^quickshell -p $HOME/Projects/wallpaper-hub/qml-switcher" 2>/dev/null

if [ $killed -eq 0 ]; then
    exit 0
fi

sleep 0.1
"$ELECTRON_BIN" "$ELECTRON_DIR" &>/dev/null &

exit 0
