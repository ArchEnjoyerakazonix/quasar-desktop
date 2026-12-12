#!/usr/bin/env bash
# Считает доступные обновления и печатает JSON:
#   {"repo": N, "aur": N, "packages": ["имя старая -> новая", ...], "error": ""}
#
# Системную базу pacman не трогаем. `pacman -Sy` на живой базе без
# последующего -Su — это частичное обновление, от которого Arch прямо
# предостерегает. Поэтому синхронизируется копия во временном каталоге — ровно
# так делает checkupdates из pacman-contrib. Самого checkupdates здесь нет, а
# ставить пакет ради двадцати строк незачем.
#
# AUR спрашивает yay, если он есть: он ходит в RPC и в базу не пишет.

set -u
tmp="${XDG_RUNTIME_DIR:-/tmp}/quasar-checkupdates"
dbpath="$(pacman-conf DBPath 2>/dev/null || echo /var/lib/pacman/)"
mkdir -p "$tmp/sync"
ln -sfn "${dbpath%/}/local" "$tmp/local"

err=""
if ! command -v fakeroot >/dev/null 2>&1; then
    err="missing fakeroot"
    repo=""
# --disable-sandbox: pacman 7 качает от пользователя alpm под Landlock, а под
# fakeroot ни то ни другое не включить. Синхронизация падала целиком, и
# скрипт честно показывал «0 обновлений» при трёхстах ожидающих.
elif ! fakeroot -- pacman -Sy --disable-sandbox --dbpath "$tmp" --logfile /dev/null >/dev/null 2>&1; then
    err="failed to sync database"
    repo=""
else
    repo="$(pacman -Qu --dbpath "$tmp" 2>/dev/null | grep -v '\[ignored\]')"
fi

aur=""
command -v yay >/dev/null 2>&1 && aur="$(timeout 30 yay -Qua 2>/dev/null)"

# Списки уходят в окружение, а не подставляются в текст программы: так
# кавычка в строке пакета ничего не сломает.
REPO="$repo" AUR="$aur" ERR="$err" python3 -c '
import json, os
repo = [l for l in os.environ["REPO"].splitlines() if l.strip()]
aur = [l for l in os.environ["AUR"].splitlines() if l.strip()]
print(json.dumps({"repo": len(repo), "aur": len(aur),
                  "packages": (repo + aur)[:200], "error": os.environ["ERR"]},
                 ensure_ascii=False))'
