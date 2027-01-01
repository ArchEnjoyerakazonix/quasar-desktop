#!/usr/bin/env python3
import os
import sys
import json
import hashlib
import re
import subprocess
from datetime import datetime
from pathlib import Path

EXTS = {'.jpg', '.jpeg', '.png', '.webp', '.mp4', '.webm', '.gif'}
VIDEO_EXTS = {'.mp4', '.webm', '.gif'}

DEFAULT_DIRS = [
    Path.home() / "Pictures/Wallpapers",
    Path.home() / "Pictures/wallpapers",
    Path.home() / ".config/wallpapers",
]

THUMB_DIR = Path.home() / ".cache/quickswitcher-thumbs"
THUMB_DIR.mkdir(parents=True, exist_ok=True)
INDEX_CACHE = THUMB_DIR / "index.json"

CLUSTERS = ["NEBULA-GRID_01", "NEBULA-GRID_02", "NEBULA-GRID_03", "NEBULA-GRID_04", "ORION_SECTOR", "CYGNUS_STREAM"]

# Девять семейств оттенка, по которым раскладывается библиотека.
#
# Раньше здесь лежали «девять точных образцов из референсного интерфейса», а
# обоям цвет назначался так: sha1(путь) % 9. То есть точка «красный» отдавала
# случайную девятую часть библиотеки, и ни одна из них не была красной. Теперь
# цвет берётся из самой картинки, а эти девять — корзины, в которые он падает.
#
# Границы по тону, в градусах; последняя корзина — для всего, у чего тона нет.
HUE_BUCKETS = [
    ("red",    "#f2492f", 345, 14),
    ("orange", "#ff8a00",  15, 44),
    ("yellow", "#ffd23f",  45, 69),
    ("green",  "#35c46b",  70, 164),
    ("cyan",   "#22b8cf", 165, 199),
    ("blue",   "#2f7ef2", 200, 254),
    ("purple", "#8b5cf6", 255, 289),
    ("pink",   "#ff3d8b", 290, 344),
]
MONO = ("mono", "#b8bdc9")

COLOR_CACHE = THUMB_DIR / "colors.json"
_color_cache = {}
_color_cache_dirty = False


def _load_color_cache():
    global _color_cache
    try:
        _color_cache = json.loads(COLOR_CACHE.read_text(encoding="utf-8"))
        if not isinstance(_color_cache, dict):
            _color_cache = {}
    except Exception:
        _color_cache = {}


def _save_color_cache():
    if not _color_cache_dirty:
        return
    try:
        tmp = COLOR_CACHE.with_suffix(f".tmp.{os.getpid()}.json")
        tmp.write_text(json.dumps(_color_cache), encoding="utf-8")
        os.replace(tmp, COLOR_CACHE)
    except Exception:
        pass


def _bucket_for(r, g, b):
    """RGB -> (ключ корзины, её цвет). Считаем тон и насыщенность сами:
    colorsys тянуть ради шести строк незачем."""
    mx, mn = max(r, g, b), min(r, g, b)
    if mx == 0:
        return MONO
    sat = (mx - mn) / mx
    # Ненасыщенное и очень тёмное тона не имеет: у чёрно-белых обоев его и
    # не должно быть, иначе они рассыпались бы по корзинам от шума.
    if sat < 0.18 or mx < 32:
        return MONO
    d = mx - mn
    if mx == r:
        hue = 60 * (((g - b) / d) % 6)
    elif mx == g:
        hue = 60 * ((b - r) / d + 2)
    else:
        hue = 60 * ((r - g) / d + 4)
    hue %= 360
    for key, hexcode, lo, hi in HUE_BUCKETS:
        if lo <= hi:
            if lo <= hue <= hi:
                return (key, hexcode)
        elif hue >= lo or hue <= hi:   # корзина через ноль — красная
            return (key, hexcode)
    return MONO


def dominant_color(sample_path, cache_key):
    """Ведущий цвет картинки, приведённый к одной из корзин.

    Берём восьмицветную гистограмму с уменьшенной копии и выбираем не самый
    частый цвет, а самый заметный: частота, умноженная на насыщенность. Иначе
    у любых обоев побеждал бы фон — чаще всего почти чёрный, — и вся
    библиотека оказалась бы в корзине «без цвета»."""
    global _color_cache_dirty
    hit = _color_cache.get(cache_key)
    if isinstance(hit, list) and len(hit) == 2:
        return tuple(hit)

    result = MONO
    try:
        out = subprocess.run(
            ["magick", f"{sample_path}[0]", "-resize", "64x64!", "-depth", "8",
             "-colors", "8", "-format", "%c", "histogram:info:-"],
            capture_output=True, text=True, timeout=20).stdout
        best = -1.0
        for m in re.finditer(r"(\d+):.*?#([0-9A-Fa-f]{6})", out):
            count = int(m.group(1))
            r = int(m.group(2)[0:2], 16)
            g = int(m.group(2)[2:4], 16)
            b = int(m.group(2)[4:6], 16)
            mx, mn = max(r, g, b), min(r, g, b)
            sat = 0.0 if mx == 0 else (mx - mn) / mx
            # Бесцветное и очень тёмное в соревновании не участвует вовсе.
            # Пока такие записи просто получали низкий балл, почти вся
            # библиотека оказывалась «без цвета»: обои тут тёмные, и фон
            # побеждал любое пятно цвета одной своей площадью. Замер: 35 из 69
            # в mono против 15 после отсева.
            if sat < 0.18 or mx < 32:
                continue
            score = count * sat
            if score > best:
                best = score
                result = _bucket_for(r, g, b)
    except Exception:
        result = MONO

    _color_cache[cache_key] = list(result)
    _color_cache_dirty = True
    return result

def format_size(bytes_size):
    if bytes_size < 1024 * 1024:
        return f"{bytes_size / 1024:.1f} KB"
    elif bytes_size < 1024 * 1024 * 1024:
        return f"{bytes_size / (1024 * 1024):.1f} MB"
    return f"{bytes_size / (1024 * 1024 * 1024):.2f} GB"

def get_thumb_path(target_path, stat):
    mtime_ms = int(stat.st_mtime * 1000)
    fingerprint = f"{target_path}\0{stat.st_size}\0{mtime_ms}"
    h = hashlib.sha256(fingerprint.encode()).hexdigest()
    return THUMB_DIR / f"{h}.jpg"

# Сколько ждать ffmpeg на одном кадре.
#
# Восемь секунд — срок для локального диска. Библиотека же лежит на сетевом
# монтировании: ~/Pictures/Wallpapers — символьная ссылка на
# ~/GoogleDrive/Wallpapers, а это fuse.rclone. Чтобы взять кадр, ffmpeg должен
# дотянуться до данных через сеть, и на холодном кэше это дольше восьми секунд
# — тем более что кадр берётся в 1920 точек, а не в мелкое превью.
#
# Замер: из 66 обоев без превью оставались 17, и все до одной — видео. Кадр с
# них снимается за 0.3–3.9 с на прогретом кэше, то есть в восьмисекундный
# потолок они упирались именно на холодном.
FFMPEG_TIMEOUT = 25


def _frame_cmd(target_path, tmp_path, seek):
    cmd = ["ffmpeg", "-threads", "2", "-y"]
    if seek:
        cmd += ["-ss", seek]
    # -update 1 — это и есть «один кадр в один файл». Без него ffmpeg делал ту
    # же работу, но ругался на имя без шаблона последовательности.
    cmd += [
        "-i", target_path, "-frames:v", "1", "-update", "1",
        "-vf", "scale='min(1920,iw)':-2", "-q:v", "2", str(tmp_path)
    ]
    return cmd


def _try_frame(target_path, thumb_path, tmp_path, seek):
    subprocess.run(_frame_cmd(target_path, tmp_path, seek),
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                   timeout=FFMPEG_TIMEOUT)
    if tmp_path.exists() and tmp_path.stat().st_size > 0:
        os.replace(tmp_path, thumb_path)
        return True
    tmp_path.unlink(missing_ok=True)
    return False


def ensure_thumbnail(target_path, thumb_path, is_video):
    if thumb_path.exists() and thumb_path.stat().st_size > 0:
        return True
    tmp_path = thumb_path.with_suffix(f".tmp.{os.getpid()}.jpg")

    if not is_video:
        try:
            from PIL import Image
            with Image.open(target_path) as im:
                im.thumbnail((680, 400), Image.Resampling.LANCZOS)
                im.convert('RGB').save(tmp_path, 'JPEG', quality=85)
            if tmp_path.exists() and tmp_path.stat().st_size > 0:
                os.replace(tmp_path, thumb_path)
                return True
        except Exception:
            tmp_path.unlink(missing_ok=True)

    # У видео две попытки, а не одна. Перемотка — самая дорогая часть работы на
    # сетевом диске, поэтому если кадр на первой секунде не дался, берём нулевой:
    # он лежит в начале файла и перематывать к нему не нужно. Заодно это
    # выручает ролики короче секунды, где перематывать просто некуда.
    attempts = ["00:00:01", None] if is_video else [None]

    for seek in attempts:
        try:
            if _try_frame(target_path, thumb_path, tmp_path, seek):
                return True
        except Exception:
            tmp_path.unlink(missing_ok=True)
    return False

def scan():
    items = []
    seen = set()

    current_wall = None
    try:
        cfg_file = Path.home() / ".config/illogical-impulse/config.json"
        if cfg_file.exists():
            with open(cfg_file) as f:
                cfg = json.load(f)
                current_wall = cfg.get("background", {}).get("wallpaperPath")
    except Exception:
        pass

    # 1. INSTANT COLD START (<2ms): If cached index exists, emit it immediately!
    had_cached_index = False
    if INDEX_CACHE.exists():
        try:
            cached_items = json.loads(INDEX_CACHE.read_text(encoding="utf-8"))
            if isinstance(cached_items, list) and len(cached_items) > 0:
                cached_items = [it for it in cached_items if it.get("path") and os.path.exists(it["path"])]
                for it in cached_items:
                    it["isCurrent"] = bool(current_wall and (it.get("path") == current_wall or it.get("filename") == os.path.basename(current_wall)))
                print(json.dumps(cached_items), flush=True)
                had_cached_index = True
        except Exception:
            pass

    _load_color_cache()

    visited_dirs = set()
    emitted_early_batch = False

    for base_dir in DEFAULT_DIRS:
        if not base_dir.exists():
            continue

        for root, dirs, files in os.walk(base_dir, followlinks=True):
            try:
                st = os.stat(root)
                dir_key = (st.st_dev, st.st_ino)
                if dir_key in visited_dirs:
                    dirs.clear()
                    continue
                visited_dirs.add(dir_key)

                # Restrict recursive search depth to 3 levels and skip trash/hidden
                dirs[:] = [d for d in dirs if not d.startswith('.') and 'trash' not in d.lower()]
                rel_depth = len(Path(root).relative_to(base_dir).parts)
                if rel_depth >= 3:
                    dirs.clear()
            except Exception:
                dirs.clear()
                continue

            for fname in files:
                if fname.startswith('.'):
                    continue
                path = Path(root) / fname
                ext = path.suffix.lower()
                if ext not in EXTS:
                    continue

                try:
                    real_path = str(path.resolve())
                    if real_path in seen:
                        continue
                    seen.add(real_path)

                    stat = path.stat()
                    # Skip empty or unreadable 0-byte files
                    if stat.st_size == 0:
                        continue

                    is_video = ext in VIDEO_EXTS
                    is_huge = stat.st_size > 12 * 1024 * 1024
                    thumb_path = get_thumb_path(real_path, stat)

                    # Always ensure a local thumbnail so QML loads from local cache, not over network FUSE
                    if not (thumb_path.exists() and thumb_path.stat().st_size > 0):
                        ensure_thumbnail(real_path, thumb_path, is_video)
                    thumb_url = f"file://{thumb_path}" if thumb_path.exists() else f"file://{real_path}"

                    file_hash = hashlib.sha256(real_path.encode()).hexdigest()[:8]
                    cluster_idx = int(hashlib.md5(real_path.encode()).hexdigest(), 16) % len(CLUSTERS)
                    # Ведущий цвет снимаем с превью, если оно есть: оно уже
                    # лежит локально, а оригинал — на сетевом диске.
                    sample = str(thumb_path) if thumb_path.exists() else real_path
                    color_key, color_hex = dominant_color(sample, thumb_path.name)

                    # Format date string
                    dt = datetime.fromtimestamp(stat.st_mtime)
                    date_str = dt.strftime("%d %b %Y").upper()

                    # Clean readable title
                    raw_title = path.stem.replace('-', ' ').replace('_', ' ')
                    clean_title = raw_title.replace('3840x2160', '').replace('1920x1080', '').replace('backiee', '').strip().upper()
                    if not clean_title:
                        clean_title = path.stem.upper()

                    # Determine resolution hint
                    resolution = "3840x2160 (4K)" if ("4k" in raw_title.lower() or "3840" in raw_title) else "1920x1080 (FHD)"

                    # Full-resolution preview for live audition background
                    # CRITICAL: For monster images (>12MB), route to 1080p/4K thumbnail to avoid exceeding Qt's 256MB decoder limit
                    if (is_video or is_huge) and thumb_path.exists():
                        preview_url = f"file://{thumb_path}"
                    else:
                        preview_url = f"file://{real_path}"

                    items.append({
                        "id": file_hash,
                        "title": clean_title,
                        "filename": path.name,
                        "path": real_path,
                        "thumbUrl": thumb_url,
                        "previewUrl": preview_url,
                        "ext": ext,
                        "isVideo": is_video,
                        "size": format_size(stat.st_size),
                        "resolution": resolution,
                        "format": CLUSTERS[cluster_idx],
                        "date": date_str,
                        "mtime": stat.st_mtime,
                        "color": color_hex,
                        "colorKey": color_key,
                        "isCurrent": (real_path == current_wall)
                    })

                    # 2. EARLY STREAMING: If no cache existed, emit first 5 items immediately (<50ms)
                    if not had_cached_index and not emitted_early_batch and len(items) >= 5:
                        print(json.dumps(items), flush=True)
                        emitted_early_batch = True

                except Exception:
                    continue

    # 3. Save to disk cache atomically for instant loads on all future runs
    try:
        tmp_cache = Path(f"{INDEX_CACHE}.tmp.{os.getpid()}")
        tmp_cache.write_text(json.dumps(items), encoding='utf-8')
        os.replace(tmp_cache, INDEX_CACHE)
    except Exception:
        pass

    _save_color_cache()

    # 4. Emit full fresh list
    print(json.dumps(items), flush=True)

if __name__ == "__main__":
    scan()
