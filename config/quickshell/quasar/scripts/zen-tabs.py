#!/usr/bin/env python3
"""
zen-tabs.py — быстрый парсер активных вкладок Zen Browser из recovery.jsonlz4.
Экспортирует актуальный список в ~/.config/quasar/open_tabs.json и stdout.
"""

import ctypes
import glob
import json
import os
import struct
import sys

def get_zen_tabs():
    patterns = [
        os.path.expanduser("~/.config/zen/*/sessionstore-backups/recovery.jsonlz4"),
        os.path.expanduser("~/.config/zen/*/sessionstore-backups/recovery.baklz4"),
        os.path.expanduser("~/.zen/*/sessionstore-backups/recovery.jsonlz4"),
    ]
    files = []
    for p in patterns:
        files.extend(glob.glob(p))
    if not files:
        return []

    # Берём самый свежий файл сессии
    files.sort(key=lambda f: os.path.getmtime(f), reverse=True)
    path = files[0]

    try:
        with open(path, "rb") as f:
            magic = f.read(8)
            if magic != b"mozLz40\x00":
                return []
            orig_size = struct.unpack("<I", f.read(4))[0]
            compressed = f.read()

        lib = ctypes.cdll.LoadLibrary("liblz4.so.1")
        lib.LZ4_decompress_safe.argtypes = [ctypes.c_char_p, ctypes.c_char_p, ctypes.c_int, ctypes.c_int]
        lib.LZ4_decompress_safe.restype = ctypes.c_int

        buf = ctypes.create_string_buffer(orig_size + 2048)
        dec_size = lib.LZ4_decompress_safe(compressed, buf, len(compressed), orig_size + 2048)
        if dec_size <= 0:
            return []

        raw_json = buf.raw[:dec_size].decode("utf-8", errors="ignore")
        data = json.loads(raw_json)

        tabs = []
        icons_dir = os.path.expanduser("~/.config/quickshell/quasar/assets/web_icons")
        
        for w in data.get("windows", []):
            for t in w.get("tabs", []):
                entries = t.get("entries", [])
                idx = t.get("index", 1) - 1
                if 0 <= idx < len(entries):
                    e = entries[idx]
                    url = e.get("url", "")
                    title = (e.get("title", "") or url).strip()
                    if not url or url.startswith("about:") or url == "chrome://" or url == "about:blank":
                        continue

                    # Определение иконки
                    u = url.lower()
                    t_low = title.lower()
                    icon = ""
                    symbol = "language"

                    if "google.com" in u and "translate" not in u and "mail" not in u:
                        icon = os.path.join(icons_dir, "google.svg")
                        symbol = "search"
                    elif "mail.google.com" in u or "gmail" in t_low:
                        symbol = "mail"
                    elif "console.cloud.google" in u:
                        symbol = "cloud"
                    elif "youtube.com" in u or "youtu.be" in u:
                        icon = os.path.join(icons_dir, "youtube.svg")
                        symbol = "smart_display"
                    elif "github.com" in u:
                        icon = os.path.join(icons_dir, "github.svg")
                        symbol = "code"
                    elif "reddit.com" in u:
                        icon = os.path.join(icons_dir, "reddit.svg")
                        symbol = "forum"
                    elif "archlinux.org" in u:
                        icon = os.path.join(icons_dir, "arch.svg")
                        symbol = "menu_book"
                    elif "translate.google" in u or "translate" in t_low:
                        icon = os.path.join(icons_dir, "translate.svg")
                        symbol = "translate"
                    elif "deepseek" in u:
                        icon = os.path.join(icons_dir, "deepseek.svg")
                        symbol = "neurology"
                    elif "chatgpt" in u or "openai" in u:
                        icon = os.path.join(icons_dir, "chatgpt.svg")
                        symbol = "chat"
                    elif "ranobe" in u:
                        symbol = "auto_stories"

                    icon_url = f"file://{icon}" if icon and os.path.exists(icon) else ""

                    tabs.append({
                        "title": title,
                        "url": url,
                        "icon": icon_url,
                        "symbol": symbol
                    })

        return tabs
    except Exception as ex:
        print(f"Error parsing session: {ex}", file=sys.stderr)
        return []

def main():
    tabs = get_zen_tabs()
    out_dir = os.path.expanduser("~/.config/quasar")
    os.makedirs(out_dir, exist_ok=True)
    out_file = os.path.join(out_dir, "open_tabs.json")
    with open(out_file, "w", encoding="utf-8") as f:
        json.dump(tabs, f, indent=2, ensure_ascii=False)
    print(json.dumps(tabs, ensure_ascii=False))

if __name__ == "__main__":
    main()
