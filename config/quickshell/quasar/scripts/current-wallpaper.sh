#!/usr/bin/env bash
# Печатает путь к обоям, которые сейчас видны на экране. Одной строкой,
# в поток ошибок не пишет ничего: оболочка читает только stdout.
#
# Даёт ответ на вопрос «из чего выводить палитру», и вопрос этот сложнее, чем
# кажется: демонов обоев на машине может работать несколько сразу, и рисует
# верхний, а не тот, у кого спросили.
#
# Замер на живой машине: одновременно работали hyprpaper, awww-daemon и
# mpvpaper. На экране была видна видеозапись из mpvpaper, а палитра выводилась
# из картинки awww, лежащей под ней, — потому что спрашивали awww. Цвета не
# имели отношения к тому, что человек видит.
#
# Порядок опроса повторяет порядок слоёв: кто рисует поверх, тот и отвечает.
#
#   1. mpvpaper — видеообои, ложатся поверх прочих;
#   2. awww/swww — помнит каждый экран отдельно;
#   3. current.conf демона обоев — запасной вариант, помнит один путь.
#
# Довод: имя монитора. Без него берётся первая попавшаяся строка.

set -u
WANT="${1:-}"

# 1. Видеообои. Процессы ищем по ссылке на исполняемый файл, а не по строке
#    запуска: поиск по строке находит и сам этот скрипт, если имя демона
#    встречается в его аргументах.
for exe in /proc/[0-9]*/exe; do
    target="$(readlink -f "$exe" 2>/dev/null)" || continue
    case "$target" in
        */mpvpaper) ;;
        *) continue ;;
    esac
    pid="${exe#/proc/}"
    pid="${pid%/exe}"
    path="$(tr '\0' '\n' < "/proc/$pid/cmdline" 2>/dev/null \
            | grep -E '\.(mp4|webm|mkv|mov|m4v|gif)$' | tail -1)"
    if [ -n "$path" ] && [ -e "$path" ]; then
        printf '%s\n' "$path"
        exit 0
    fi
done

# 2. Демон картинок. Строки вида
#    ": eDP-1: 1920x1080, scale: 1, currently displaying: image: /путь"
query=""
for client in awww swww; do
    if command -v "$client" >/dev/null 2>&1; then
        query="$("$client" query 2>/dev/null)" && [ -n "$query" ] && break
    fi
done

if [ -n "$query" ]; then
    line=""
    [ -n "$WANT" ] && line="$(printf '%s\n' "$query" | grep -m1 -F ": $WANT:")"
    [ -z "$line" ] && line="$(printf '%s\n' "$query" | head -1)"
    path="${line##*: }"
    if [ -n "$path" ] && [ -e "$path" ]; then
        printf '%s\n' "$path"
        exit 0
    fi
fi

# 3. Последняя запись демона обоев. Знает один путь на всех, поэтому и стоит
#    последней: при двух мониторах это может быть путь чужого экрана.
conf="$HOME/.config/hypr/wallpaper-daemon/config/current.conf"
if [ -r "$conf" ]; then
    path="$(head -1 "$conf" 2>/dev/null)"
    [ -n "$path" ] && [ -e "$path" ] && printf '%s\n' "$path"
fi

exit 0
