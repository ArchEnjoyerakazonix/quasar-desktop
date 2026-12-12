#!/usr/bin/env python3
"""
zen-most-visited.py — Извлечение топ-8 наиболее посещаемых сайтов из истории Zen Browser (places.sqlite).
Экспортирует в ~/.config/quasar/most_visited.json и stdout.
"""

import glob
import json
import os
import shutil
import sqlite3
import sys
from urllib.parse import urlparse

DOMAIN_LABELS = {
    "isa.i18.crp.sh": "ISA CTF",
    "lichess.org": "Lichess",
    "steamrip.com": "SteamRip",
    "bleach.fandom.com": "Bleach Wiki",
    "fandom.com": "Fandom",
    "mangadex.org": "MangaDex",
    "labs.tumo.world": "TUMO Labs",
    "notebook.google.com": "Notebook",
    "roblox.com": "Roblox",
    "twitch.tv": "Twitch",
    "discord.com": "Discord",
    "telegram.org": "Telegram",
    "news.ycombinator.com": "Hacker News",
    "wikipedia.org": "Wikipedia",
    "stackoverflow.com": "StackOverflow",
    "gitlab.com": "GitLab",
    "music.youtube.com": "YT Music",
    "spotify.com": "Spotify",
    "netflix.com": "Netflix",
    "vk.com": "VK",
    "rutracker.org": "RuTracker"
}

DEFAULT_TOP_SITES = [
    {"label": "ISA CTF", "url": "https://isa.i18.crp.sh/app/gamenet/ctf/mission-board", "icon": "ctf.svg"},
    {"label": "Lichess", "url": "https://lichess.org/", "icon": "lichess.svg"},
    {"label": "SteamRip", "url": "https://steamrip.com/", "icon": "steam.svg"},
    {"label": "Bleach Wiki", "url": "https://bleach.fandom.com/", "icon": "fandom.svg"},
    {"label": "MangaDex", "url": "https://mangadex.org/", "icon": "mangadex.svg"},
    {"label": "TUMO Labs", "url": "https://labs.tumo.world/", "icon": "tumo.svg"},
    {"label": "Notebook", "url": "https://notebook.google.com/", "icon": "notebook.svg"},
    {"label": "Roblox", "url": "https://www.roblox.com/", "icon": "roblox.svg"}
]

def get_quick_links_urls():
    bm_path = os.path.expanduser("~/.config/quasar/bookmarks.json")
    urls = set()
    if os.path.exists(bm_path):
        try:
            with open(bm_path, "r", encoding="utf-8") as f:
                bms = json.load(f)
                for b in bms:
                    u = b.get("url", "")
                    parsed = urlparse(u)
                    if parsed.netloc:
                        urls.add(parsed.netloc.lower().replace("www.", ""))
        except:
            pass
    # Базовые исключения (уже есть в Quick Links)
    urls.update(["google.com", "youtube.com", "github.com", "reddit.com", "deepseek.com", "chatgpt.com", "openai.com", "translate.google.com", "archlinux.org"])
    return urls

def extract_most_visited():
    patterns = [
        os.path.expanduser("~/.config/zen/*/places.sqlite"),
        os.path.expanduser("~/.zen/*/places.sqlite"),
    ]
    files = []
    for p in patterns:
        files.extend(glob.glob(p))
    if not files:
        return DEFAULT_TOP_SITES

    # Берём файл с самым свежим временем изменения
    files.sort(key=lambda f: os.path.getmtime(f), reverse=True)
    db_source = files[0]
    db_copy = "/tmp/zen_places_mv.sqlite"

    try:
        shutil.copyfile(db_source, db_copy)
    except Exception as e:
        return DEFAULT_TOP_SITES

    excluded_domains = get_quick_links_urls()
    visited_sites = []
    seen_domains = set()

    try:
        con = sqlite3.connect(db_copy)
        cur = con.cursor()
        cur.execute("""
            SELECT url, title, visit_count
            FROM moz_places
            WHERE visit_count > 0 AND url LIKE 'http%'
            ORDER BY visit_count DESC
            LIMIT 200
        """)

        for url, title, count in cur.fetchall():
            try:
                parsed = urlparse(url)
                netloc = parsed.netloc.lower()
                if not netloc:
                    continue
                if netloc.startswith("target01") or netloc.startswith("localhost") or "127.0.0.1" in netloc:
                    continue
                clean_domain = netloc.replace("www.", "")
                if clean_domain in seen_domains or clean_domain in excluded_domains:
                    continue

                seen_domains.add(clean_domain)

                # Определение понятного названия
                label = DOMAIN_LABELS.get(netloc) or DOMAIN_LABELS.get(clean_domain)
                if not label:
                    if title and len(title.strip()) > 0 and len(title.strip()) <= 16:
                        label = title.strip()
                    else:
                        label = clean_domain.split(".")[0].capitalize()

                target_url = f"{parsed.scheme}://{netloc}/"
                visited_sites.append({
                    "label": label,
                    "url": target_url,
                    "domain": clean_domain
                })

                if len(visited_sites) >= 8:
                    break
            except:
                pass
        con.close()
    except Exception as ex:
        pass

    # Дополняем дефолтными сайтами, если в истории набралось меньше 8
    for def_site in DEFAULT_TOP_SITES:
        if len(visited_sites) >= 8:
            break
        parsed_def = urlparse(def_site["url"]).netloc.lower().replace("www.", "")
        if parsed_def not in seen_domains:
            visited_sites.append(def_site)
            seen_domains.add(parsed_def)

    return visited_sites[:8]

def main():
    sites = extract_most_visited()
    out_dir = os.path.expanduser("~/.config/quasar")
    os.makedirs(out_dir, exist_ok=True)
    out_file = os.path.join(out_dir, "most_visited.json")
    with open(out_file, "w", encoding="utf-8") as f:
        json.dump(sites, f, indent=2, ensure_ascii=False)
    print(json.dumps(sites, ensure_ascii=False))

if __name__ == "__main__":
    main()
