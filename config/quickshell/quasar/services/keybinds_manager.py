#!/usr/bin/env python3
import os
import sys
import json
import re
import subprocess
import glob

KEYBINDS_PATH = os.path.expanduser("~/.config/hypr/custom/keybinds.lua")

def normalize_combo(combo):
    """Normalizes modifier names and formatting to valid Hyprland syntax (e.g. 'super+p' -> 'SUPER + P')."""
    if not combo:
        return ""
    parts = [p.strip() for p in combo.split("+") if p.strip()]
    if not parts:
        return combo.strip().upper()

    mods_map = {
        "super": "SUPER",
        "win": "SUPER",
        "cmd": "SUPER",
        "ctrl": "CTRL",
        "control": "CTRL",
        "alt": "ALT",
        "opt": "ALT",
        "option": "ALT",
        "shift": "SHIFT"
    }
    
    cleaned_parts = []
    for p in parts:
        low = p.lower()
        if low in mods_map:
            cleaned_parts.append(mods_map[low])
        else:
            if len(p) == 1:
                cleaned_parts.append(p.upper())
            elif low in ["space", "return", "tab", "escape", "backspace", "delete"]:
                cleaned_parts.append(low.capitalize())
            else:
                cleaned_parts.append(p)

    return " + ".join(cleaned_parts)

def get_installed_apps():
    """Scans .desktop files in system and user directories and returns list of apps."""
    dirs = [
        os.path.expanduser("~/.local/share/applications"),
        "/usr/local/share/applications",
        "/usr/share/applications"
    ]
    apps = []
    seen_ids = set()

    for d in dirs:
        if not os.path.isdir(d):
            continue
        for root, _, files in os.walk(d):
            for file in files:
                if not file.endswith(".desktop"):
                    continue
                app_id = file[:-8]
                if app_id in seen_ids:
                    continue
                path = os.path.join(root, file)
                try:
                    name, exec_cmd, icon, nodisplay, comment = None, None, None, False, ""
                    with open(path, "r", encoding="utf-8", errors="ignore") as f:
                        for line in f:
                            line = line.strip()
                            if line == "[Desktop Entry]":
                                continue
                            if line.startswith("[") and line != "[Desktop Entry]":
                                break
                            if line.startswith("Name=") and not name:
                                name = line[5:].strip()
                            elif line.startswith("Exec=") and not exec_cmd:
                                exec_cmd = line[5:].strip()
                            elif line.startswith("Icon=") and not icon:
                                icon = line[5:].strip()
                            elif line.startswith("NoDisplay=true"):
                                nodisplay = True
                            elif line.startswith("Comment=") and not comment:
                                comment = line[8:].strip()

                    if name and exec_cmd and not nodisplay:
                        clean_exec = re.sub(r"%[a-zA-Z]", "", exec_cmd).strip()
                        seen_ids.add(app_id)
                        apps.append({
                            "id": app_id,
                            "name": name,
                            "exec": clean_exec,
                            "raw_exec": exec_cmd,
                            "icon": icon or "application-x-executable",
                            "comment": comment
                        })
                except Exception:
                    continue

    apps.sort(key=lambda x: x["name"].lower())
    return apps

def parse_keybinds():
    """Parses ~/.config/hypr/custom/keybinds.lua into a structured JSON list."""
    if not os.path.exists(KEYBINDS_PATH):
        return []

    binds = []
    with open(KEYBINDS_PATH, "r", encoding="utf-8", errors="ignore") as f:
        for line_idx, line in enumerate(f):
            line_str = line.strip()
            if not line_str or line_str.startswith("--"):
                continue

            m = re.search(r'hl\.bind\(\s*["\']([^"\']+)["\']\s*,\s*([^,]+)\s*(?:,\s*\{([^}]*)\})?\s*\)', line_str)
            if m:
                combo = m.group(1).strip()
                action_raw = m.group(2).strip()
                meta_raw = m.group(3) or ""

                desc = ""
                desc_m = re.search(r'description\s*=\s*["\']([^"\']+)["\']', meta_raw)
                if desc_m:
                    desc = desc_m.group(1)

                exec_cmd = ""
                cmd_m = re.search(r'hl\.dsp\.exec_cmd\(\s*["\']([^"\']+)["\']\s*\)', action_raw)
                if cmd_m:
                    exec_cmd = cmd_m.group(1)
                else:
                    exec_cmd = action_raw

                binds.append({
                    "id": line_idx,
                    "combo": combo,
                    "exec": exec_cmd,
                    "description": desc or exec_cmd,
                    "raw_line": line_str
                })

    return binds

def save_keybind(combo, command, description):
    """Appends or updates a keybind in keybinds.lua."""
    os.makedirs(os.path.dirname(KEYBINDS_PATH), exist_ok=True)
    clean_combo = normalize_combo(combo)

    lines = []
    if os.path.exists(KEYBINDS_PATH):
        with open(KEYBINDS_PATH, "r", encoding="utf-8") as f:
            lines = f.readlines()

    norm_target = clean_combo.replace(" ", "").upper()
    new_line = f'hl.bind("{clean_combo}", hl.dsp.exec_cmd("{command}"), {{ description = "{description}" }})\n'

    updated = False
    new_lines = []
    for line in lines:
        m = re.search(r'hl\.bind\(\s*["\']([^"\']+)["\']', line)
        if m and m.group(1).replace(" ", "").upper() == norm_target:
            new_lines.append(new_line)
            updated = True
        else:
            new_lines.append(line)

    if not updated:
        new_lines.append(new_line)

    with open(KEYBINDS_PATH, "w", encoding="utf-8") as f:
        f.writelines(new_lines)

    subprocess.run(["hyprctl", "reload"], check=False, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    return True

def delete_keybind(combo):
    """Deletes a keybind from keybinds.lua by combo string."""
    if not os.path.exists(KEYBINDS_PATH):
        return True

    norm_target = combo.replace(" ", "").upper()
    with open(KEYBINDS_PATH, "r", encoding="utf-8") as f:
        lines = f.readlines()

    new_lines = []
    for line in lines:
        m = re.search(r'hl\.bind\(\s*["\']([^"\']+)["\']', line)
        if m and m.group(1).replace(" ", "").upper() == norm_target:
            continue
        new_lines.append(line)

    with open(KEYBINDS_PATH, "w", encoding="utf-8") as f:
        f.writelines(new_lines)

    subprocess.run(["hyprctl", "reload"], check=False, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    return True

def main():
    if len(sys.argv) < 2:
        print(json.dumps({"error": "No command specified"}))
        return

    cmd = sys.argv[1]
    if cmd == "list_apps":
        print(json.dumps(get_installed_apps()))
    elif cmd == "list_binds":
        print(json.dumps(parse_keybinds()))
    elif cmd == "save":
        if len(sys.argv) >= 5:
            combo = sys.argv[2]
            exec_cmd = sys.argv[3]
            desc = sys.argv[4]
            save_keybind(combo, exec_cmd, desc)
            print(json.dumps({"success": True, "binds": parse_keybinds()}))
        else:
            print(json.dumps({"error": "Missing arguments for save"}))
    elif cmd == "delete":
        if len(sys.argv) >= 3:
            combo = sys.argv[2]
            delete_keybind(combo)
            print(json.dumps({"success": True, "binds": parse_keybinds()}))
        else:
            print(json.dumps({"error": "Missing arguments for delete"}))
    else:
        print(json.dumps({"error": f"Unknown command {cmd}"}))

if __name__ == "__main__":
    main()
