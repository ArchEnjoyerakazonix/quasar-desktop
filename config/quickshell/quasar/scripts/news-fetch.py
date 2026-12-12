#!/usr/bin/env python3
"""Собирает ленты для левой шторки и печатает их одним JSON.

Источники читаются через RSS/Atom, а не через API: реддит на JSON-запросы без
ключа отвечает 403, а его .rss отдаёт то же самое без регистрации. Форум Arch
API не имеет вовсе, только extern.php с лентой.

Каждый источник качается отдельно и падает отдельно: лежащий Phoronix не
должен оставлять пустыми остальные вкладки. Удачный результат складывается в
кэш, и при сбое источник берётся оттуда с пометкой stale — лучше вчерашние
новости, чем пустой экран с ошибкой.

Вывод: {"fetched": <unix>, "sources": {id: {"items": [...], "stale": bool,
"error": str}}}. Элемент: title, link, time (unix), author, thumb, comments.
"""
import concurrent.futures
import email.utils
import html
import json
import os
import re
import sys
import time
import urllib.error
import urllib.request
import xml.etree.ElementTree as ET
from datetime import datetime

UA = "quasar-shell/1.0 (linux desktop news panel)"
CACHE = os.path.expanduser("~/.cache/quasar/news.json")
LIMIT = 25

SOURCES = {
    "arch":      "https://archlinux.org/feeds/news/",
    "forum":     "https://bbs.archlinux.org/extern.php?action=feed&type=atom",
    "reddit":    "https://www.reddit.com/r/archlinux+unixporn+hyprland/hot/.rss?limit=90",
    "phoronix":  "https://www.phoronix.com/rss.php",
    "hn":        "https://hnrss.org/frontpage",
}

# Сабреддиты приходят одной лентой и раскладываются по категории записи.
# Отдельные запросы на каждый реддит режет: без ключа он пускает примерно один
# запрос в несколько секунд, и второй и третий получали 429.
REDDIT = ("archlinux", "unixporn", "hyprland")

A = "{http://www.w3.org/2005/Atom}"
MEDIA = "{http://search.yahoo.com/mrss/}"
DC = "{http://purl.org/dc/elements/1.1/}"
IMG = re.compile(r'<img[^>]+src="([^"]+)"', re.I)


def _time(text):
    if not text:
        return 0
    text = text.strip()
    try:
        return int(email.utils.parsedate_to_datetime(text).timestamp())
    except (TypeError, ValueError):
        pass
    try:
        return int(datetime.fromisoformat(text.replace("Z", "+00:00")).timestamp())
    except ValueError:
        return 0


def _thumb(node, body):
    """Картинка к записи: сначала явная миниатюра, потом первая <img> в тексте.

    У реддита превью бывают ссылками на сам пост с заглушкой «self» или
    «default» вместо адреса — такие отбрасываются.
    """
    for tag in (MEDIA + "thumbnail", MEDIA + "content"):
        el = node.find(tag)
        if el is not None and el.get("url", "").startswith("http"):
            return html.unescape(el.get("url"))
    match = IMG.search(body or "")
    if match and match.group(1).startswith("http"):
        return html.unescape(match.group(1))
    return ""


def _clean(text):
    return html.unescape(re.sub(r"\s+", " ", text or "")).strip()


def parse(raw):
    root = ET.fromstring(raw)
    items = []
    limit = LIMIT * len(REDDIT)
    if root.tag == A + "feed":
        for e in root.findall(A + "entry")[:limit]:
            link = e.find(A + "link")
            author = e.find(A + "author/" + A + "name")
            body = e.findtext(A + "content") or e.findtext(A + "summary") or ""
            items.append({
                "title": _clean(e.findtext(A + "title")),
                "link": link.get("href", "") if link is not None else "",
                "time": _time(e.findtext(A + "published") or e.findtext(A + "updated")),
                "author": _clean(author.text if author is not None else "").removeprefix("/u/"),
                "thumb": _thumb(e, body),
                "comments": "",
                "sub": (e.find(A + "category").get("term", "")
                        if e.find(A + "category") is not None else ""),
            })
    else:
        for e in root.iter("item"):
            if len(items) >= LIMIT:
                break
            body = e.findtext("description") or ""
            items.append({
                "title": _clean(e.findtext("title")),
                "link": (e.findtext("link") or "").strip(),
                "time": _time(e.findtext("pubDate") or e.findtext(DC + "date")),
                "author": _clean(e.findtext(DC + "creator") or e.findtext("author")),
                "thumb": _thumb(e, body),
                "comments": (e.findtext("comments") or "").strip(),
            })
    # Закреплённые посты реддита висят сверху годами. В ленте «что нового»
    # им не место, поэтому порядок — по времени, а не как отдал источник.
    items.sort(key=lambda i: i["time"], reverse=True)
    return items


def fetch(url):
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    for attempt in range(2):
        try:
            with urllib.request.urlopen(req, timeout=12) as resp:
                return parse(resp.read())
        except urllib.error.HTTPError as exc:
            if exc.code != 429 or attempt:
                raise
            time.sleep(4)
    return []


def split_reddit(items):
    by_sub = {sub: [] for sub in REDDIT}
    for item in items:
        sub = item.get("sub", "").lower()
        if sub in by_sub and len(by_sub[sub]) < LIMIT:
            by_sub[sub].append(item)
    return by_sub


def main():
    wanted = sys.argv[1:] or list(SOURCES)
    try:
        with open(CACHE) as f:
            cached = json.load(f).get("sources", {})
    except (OSError, ValueError):
        cached = {}

    out = {}
    with concurrent.futures.ThreadPoolExecutor(len(wanted)) as pool:
        jobs = {pool.submit(fetch, SOURCES[s]): s for s in wanted if s in SOURCES}
        for job in concurrent.futures.as_completed(jobs):
            sid = jobs[job]
            names = REDDIT if sid == "reddit" else (sid,)
            try:
                items = job.result()
                parts = split_reddit(items) if sid == "reddit" else {sid: items}
                for name in names:
                    out[name] = {"items": parts[name], "stale": False, "error": ""}
            except Exception as exc:  # noqa: BLE001 — любой сбой источника одинаков
                for name in names:
                    old = cached.get(name, {}).get("items", [])
                    out[name] = {"items": old, "stale": True, "error": str(exc)[:160]}

    merged = dict(cached)
    merged.update(out)
    result = {"fetched": int(time.time()), "sources": merged}
    os.makedirs(os.path.dirname(CACHE), exist_ok=True)
    tmp = CACHE + ".tmp"
    with open(tmp, "w") as f:
        json.dump(result, f, ensure_ascii=False)
    os.replace(tmp, CACHE)
    json.dump(result, sys.stdout, ensure_ascii=False)


if __name__ == "__main__":
    main()
