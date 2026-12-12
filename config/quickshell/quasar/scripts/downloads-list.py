#!/usr/bin/env python3
"""
downloads-list.py — Сканирование последних загруженных файлов из ~/Downloads.
Экспортирует в ~/.config/quasar/recent_downloads.json и stdout.
"""

import json
import os
import time

def scan_downloads(limit=30):
    downloads_dir = os.path.expanduser("~/Downloads")
    if not os.path.isdir(downloads_dir):
        return []

    entries = []
    seen_realpaths = set()

    try:
        filenames = os.listdir(downloads_dir)
    except:
        return []

    for item in filenames:
        if item.startswith("."):
            continue
        full_path = os.path.join(downloads_dir, item)
        real_path = os.path.realpath(full_path)
        if real_path in seen_realpaths:
            continue
        seen_realpaths.add(real_path)

        try:
            st = os.stat(full_path)
        except:
            continue

        is_dir = os.path.isdir(full_path)
        size = st.st_size
        mtime = st.st_mtime

        if is_dir:
            size_str = "Folder"
        elif size >= 1024 * 1024 * 1024:
            size_str = f"{size / (1024**3):.1f} GB"
        elif size >= 1024 * 1024:
            size_str = f"{size / (1024**2):.1f} MB"
        elif size >= 1024:
            size_str = f"{size / 1024:.0f} KB"
        else:
            size_str = f"{size} B"

        ext = os.path.splitext(item)[1].lower()

        if is_dir:
            icon = "folder"
            color = "#FFA726"
            category = "folder"
        elif ext in [".zip", ".rar", ".7z", ".tar", ".gz", ".bz2", ".xz"]:
            icon = "folder_zip"
            color = "#FFA726"
            category = "archive"
        elif ext in [".java", ".py", ".sh", ".js", ".ts", ".json", ".cpp", ".c", ".rs", ".html", ".css", ".lua"]:
            icon = "code"
            color = "#42A5F5"
            category = "code"
        elif ext in [".mp3", ".wav", ".flac", ".ogg", ".m4a"]:
            icon = "headphones"
            color = "#AB47BC"
            category = "audio"
        elif ext in [".rbxl", ".rbxlx", ".exe", ".bin", ".apk", ".torrent"]:
            icon = "sports_esports" if ext != ".torrent" else "cloud_download"
            color = "#26A69A"
            category = "game" if ext != ".torrent" else "torrent"
        elif ext in [".pdf", ".txt", ".md", ".doc", ".docx"]:
            icon = "description"
            color = "#EF5350"
            category = "doc"
        elif ext in [".png", ".jpg", ".jpeg", ".webp", ".svg", ".gif"]:
            icon = "image"
            color = "#66BB6A"
            category = "image"
        elif ext in [".mp4", ".mkv", ".webm", ".avi"]:
            icon = "movie"
            color = "#EC407A"
            category = "video"
        else:
            icon = "draft"
            color = "#78909C"
            category = "file"

        now = time.time()
        diff = now - mtime
        if diff < 3600:
            time_str = f"{int(diff/60)}m ago" if diff > 60 else "just now"
        elif diff < 86400:
            time_str = f"{int(diff/3600)}h ago"
        elif diff < 86400 * 2:
            time_str = "Yesterday"
        elif diff < 86400 * 7:
            time_str = f"{int(diff/86400)}d ago"
        else:
            time_str = time.strftime("%b %d", time.localtime(mtime))

        entries.append({
            "name": item,
            "path": full_path,
            "size": size_str,
            "time": time_str,
            "icon": icon,
            "color": color,
            "category": category,
            "mtime": mtime
        })

    entries.sort(key=lambda x: x["mtime"], reverse=True)
    return entries[:limit]

def main():
    downloads = scan_downloads(30)
    out_dir = os.path.expanduser("~/.config/quasar")
    os.makedirs(out_dir, exist_ok=True)
    out_file = os.path.join(out_dir, "recent_downloads.json")
    with open(out_file, "w", encoding="utf-8") as f:
        json.dump(downloads, f, indent=2, ensure_ascii=False)
    print(json.dumps(downloads, ensure_ascii=False))

if __name__ == "__main__":
    main()
