#!/usr/bin/env python3
import os
import glob
import configparser
import json

def update_app_icons():
    icon_index = {}
    search_roots = [
        '/usr/share/pixmaps',
        os.path.expanduser('~/.local/share/icons'),
        '/usr/share/icons/Papirus',
        '/usr/share/icons/Papirus-Dark',
        '/usr/share/icons/hicolor',
        '/usr/share/icons/breeze-plus',
        '/usr/share/icons/breeze-dark',
        '/usr/share/icons/breeze',
        '/usr/share/icons/Adwaita',
        '/var/lib/flatpak/exports/share/icons',
        os.path.expanduser('~/.local/share/flatpak/exports/share/icons')
    ]

    for root_dir in search_roots:
        if not os.path.exists(root_dir):
            continue
        for dirpath, _, filenames in os.walk(root_dir):
            for fn in filenames:
                name, ext = os.path.splitext(fn)
                if ext in ('.svg', '.png', '.xpm'):
                    lower_name = name.lower()
                    full_path = 'file://' + os.path.join(dirpath, fn)
                    if name not in icon_index or ext == '.svg':
                        icon_index[name] = full_path
                    if lower_name not in icon_index or ext == '.svg':
                        icon_index[lower_name] = full_path

    desktop_dirs = [
        '/usr/share/applications',
        os.path.expanduser('~/.local/share/applications'),
        '/var/lib/flatpak/exports/share/applications',
        os.path.expanduser('~/.local/share/flatpak/exports/share/applications')
    ]

    p_existing = os.path.expanduser('~/.config/quasar/app_icons.json')
    existing_map = {}
    if os.path.exists(p_existing):
        try:
            with open(p_existing, 'r', encoding='utf-8') as f:
                existing_map = json.load(f)
        except Exception:
            pass

    app_map = dict(existing_map)

    for d in desktop_dirs:
        if not os.path.exists(d):
            continue
        for f in glob.glob(f'{d}/**/*.desktop', recursive=True):
            cp = configparser.ConfigParser(interpolation=None)
            try:
                cp.read(f, encoding='utf-8')
                if 'Desktop Entry' not in cp:
                    continue
                entry = cp['Desktop Entry']
                icon = entry.get('Icon', '')
                wmclass = entry.get('StartupWMClass', '')
                name = entry.get('Name', '')
                base_f = os.path.basename(f)
                stem_f = os.path.splitext(base_f)[0]
                clean_stem = stem_f.split('._')[0]
                
                icon_url = ''
                if icon:
                    if os.path.isabs(icon) and os.path.exists(icon):
                        icon_url = 'file://' + icon
                    else:
                        icon_url = icon_index.get(icon) or icon_index.get(icon.lower()) or ''
                
                if not icon_url and clean_stem:
                    icon_url = icon_index.get(clean_stem) or icon_index.get(clean_stem.lower()) or ''
                    
                if icon_url:
                    keys = {stem_f, clean_stem, wmclass, icon, name}
                    for k in list(keys):
                        if k:
                            keys.add(k.lower())
                            parts = k.split('.')
                            if len(parts) > 1 and len(parts[-1]) > 2:
                                keys.add(parts[-1])
                                keys.add(parts[-1].lower())
                    for k in keys:
                        if k:
                            app_map[k] = icon_url
                            app_map[k.lower()] = icon_url
            except Exception:
                pass

    os.makedirs(os.path.dirname(p_existing), exist_ok=True)
    with open(p_existing, 'w', encoding='utf-8') as f:
        json.dump(app_map, f, indent=2, ensure_ascii=False)

if __name__ == '__main__':
    update_app_icons()
