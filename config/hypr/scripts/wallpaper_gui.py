#!/usr/bin/env python3
"""ArchEclipse Clean Vertical Slices Wallpaper Selector.

Features:
- Instant UI launch (<20ms) anchored to screen bottom via GTK4 LayerShell
- Clean horizontal strip of vertical wallpaper slices (70x120px)
- Simple mode controls: [workspace] [sddm] [lockscreen]
- NO top workspace carousel, NO ugly white borders!
"""

from __future__ import annotations

import glob
import json
import os
import subprocess
import sys
import threading

import gi
gi.require_version("Gtk", "4.0")
gi.require_version("Gdk", "4.0")
gi.require_version("GdkPixbuf", "2.0")
gi.require_version("Gtk4LayerShell", "1.0")

from gi.repository import Gdk, GdkPixbuf, Gio, GLib, Gtk, Gtk4LayerShell

WALL_DIRS = [
    os.path.expanduser("~/Pictures/wallpapers"),
    os.path.expanduser("~/Pictures/Wallpapers"),
    os.path.expanduser("~/Pictures/Wallpapers/Dynamic-Wallpapers"),
    os.path.expanduser("~/dotfiles/wallpapers"),
    os.path.expanduser("~/.config/wallpapers"),
    os.path.expanduser("~/.cache/caelestia/wallpapers"),
    os.path.expanduser("~/Pictures"),
]
THUMB_CACHE_DIR = os.path.expanduser("~/.cache/wallpaper_thumbs")
SET_WALL_SCRIPT = os.path.expanduser("~/.config/hypr/wallpaper-daemon/set-wallpaper.sh")

os.makedirs(THUMB_CACHE_DIR, exist_ok=True)

CSS_STYLES = """
window {
    background-color: transparent;
}
button {
    background: none;
    border: none;
    padding: 0;
    margin: 0;
    box-shadow: none;
    outline: none;
}
button:hover {
    background: none;
    border: none;
    box-shadow: none;
}
.overlay-bar {
    background-color: rgba(14, 16, 22, 0.90);
    border-top: 1px solid rgba(255, 255, 255, 0.1);
    padding: 12px 20px 14px 20px;
}
.section-title {
    font-size: 11px;
    font-weight: 600;
    color: #a6adc8;
}
.mode-btn {
    background-color: rgba(255, 255, 255, 0.06);
    color: #a6adc8;
    border: 1px solid rgba(255, 255, 255, 0.08);
    border-radius: 8px;
    padding: 3px 10px;
    font-size: 11px;
    font-weight: 600;
}
.mode-btn.active {
    background-color: rgba(255, 255, 255, 0.18);
    color: #ffffff;
    border-color: rgba(255, 255, 255, 0.25);
}
.slice-card {
    border-radius: 12px;
    border: 1px solid rgba(255, 255, 255, 0.08);
    background-color: #11111b;
    overflow: hidden;
    transition: transform 0.2s ease, border-color 0.2s ease;
}
.slice-card:hover {
    border-color: #89b4fa;
    transform: translateY(-3px);
    box-shadow: 0 6px 16px rgba(137, 180, 250, 0.3);
}
.fmt-badge {
    background-color: rgba(0, 0, 0, 0.8);
    color: #a6adc8;
    font-size: 9px;
    font-weight: 700;
    border-radius: 4px;
    padding: 1px 4px;
    margin: 3px;
}
"""


def get_slice_thumbnail(path: str) -> str | None:
    """Generate or return cached slim vertical slice thumbnail (100x200)."""
    try:
        thumb_name = f"slice_{abs(hash(path))}.jpg"
        thumb_path = os.path.join(THUMB_CACHE_DIR, thumb_name)

        if os.path.exists(thumb_path):
            return thumb_path

        ext = os.path.splitext(path)[1].lower()
        if ext in [".mp4", ".webm"]:
            cmd = ["ffmpeg", "-y", "-ss", "00:00:02", "-i", path, "-vframes", "1", "-vf", "scale=800:-1", "-q:v", "2", thumb_path]
            subprocess.run(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=2)
            if os.path.exists(thumb_path):
                return thumb_path
        elif ext in [".jpg", ".png", ".jpeg", ".webp"]:
            pb = GdkPixbuf.Pixbuf.new_from_file_at_scale(path, 500, 800, True)
            pb.savev(thumb_path, "jpeg", ["quality"], ["95"])
            return thumb_path
    except Exception:
        pass
    return None


class ArchVerticalSliceSwitcher(Gtk.Application):

    def __init__(self) -> None:
        super().__init__(application_id=None)

    def do_activate(self) -> None:
        window = Gtk.ApplicationWindow(application=self)
        try:
            Gtk4LayerShell.init_for_window(window)
            Gtk4LayerShell.set_layer(window, Gtk4LayerShell.Layer.OVERLAY)
            Gtk4LayerShell.set_keyboard_mode(window, Gtk4LayerShell.KeyboardMode.EXCLUSIVE)
            Gtk4LayerShell.set_anchor(window, Gtk4LayerShell.Edge.BOTTOM, True)
            Gtk4LayerShell.set_anchor(window, Gtk4LayerShell.Edge.LEFT, True)
            Gtk4LayerShell.set_anchor(window, Gtk4LayerShell.Edge.RIGHT, True)
        except Exception:
            window.set_fullscreen(True)

        # CSS
        provider = Gtk.CssProvider()
        provider.load_from_data(CSS_STYLES.encode("utf-8"))
        Gtk.StyleContext.add_provider_for_display(
            Gdk.Display.get_default(), provider, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION
        )

        # Press Escape to close
        key_ctl = Gtk.EventControllerKey()
        key_ctl.connect("key-pressed", lambda c, keyval, keycode, state: window.close() if keyval == Gdk.KEY_Escape else False)
        window.add_controller(key_ctl)

        main_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=8)
        main_box.add_css_class("overlay-bar")

        # 1. Minimal Control Bar
        ctrl_box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        ctrl_box.set_halign(Gtk.Align.CENTER)

        btn_ws = Gtk.Button(label="workspace")
        btn_ws.add_css_class("mode-btn")
        btn_ws.add_css_class("active")

        btn_sddm = Gtk.Button(label="sddm")
        btn_sddm.add_css_class("mode-btn")

        btn_lock = Gtk.Button(label="lockscreen")
        btn_lock.add_css_class("mode-btn")

        ctrl_box.append(btn_ws)
        ctrl_box.append(btn_sddm)
        ctrl_box.append(btn_lock)

        lbl_target = Gtk.Label(label="Wallpaper ➔ current workspace")
        lbl_target.add_css_class("section-title")
        ctrl_box.append(lbl_target)

        main_box.append(ctrl_box)

        # 2. Horizontal Gallery Strip of Slim Vertical Slices
        gallery_box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=6)
        gallery_scroll = Gtk.ScrolledWindow()
        gallery_scroll.set_policy(Gtk.PolicyType.AUTOMATIC, Gtk.PolicyType.NEVER)
        gallery_scroll.set_min_content_height(125)
        gallery_scroll.set_child(gallery_box)
        main_box.append(gallery_scroll)

        # Gather all wallpapers
        wallpapers = []
        for w_dir in WALL_DIRS:
            if os.path.exists(w_dir):
                for root, _, files in os.walk(w_dir):
                    for file in files:
                        if file.lower().endswith((".mp4", ".webm", ".jpg", ".jpeg", ".png", ".webp")):
                            wallpapers.append(os.path.join(root, file))

        wallpapers = sorted(list(set(wallpapers)))

        def populate_slices():
            for wall_path in wallpapers:
                thumb = get_slice_thumbnail(wall_path)
                ext_name = os.path.splitext(wall_path)[1].replace(".", "").lower()

                def add_slice_ui(p=wall_path, t=thumb, e=ext_name):
                    card_overlay = Gtk.Overlay()
                    card_overlay.add_css_class("slice-card")
                    card_overlay.set_size_request(70, 120)

                    if t and os.path.exists(t):
                        pic = Gtk.Picture.new_for_filename(t)
                    else:
                        pic = Gtk.Picture()

                    pic.set_content_fit(Gtk.ContentFit.COVER)
                    card_overlay.set_child(pic)

                    badge = Gtk.Label(label=e)
                    badge.add_css_class("fmt-badge")
                    badge.set_halign(Gtk.Align.END)
                    badge.set_valign(Gtk.Align.END)
                    card_overlay.add_overlay(badge)

                    btn = Gtk.Button()
                    btn.set_child(card_overlay)

                    def make_apply_handler(path_to_apply: str):
                        def on_click(b):
                            try:
                                out = subprocess.check_output(["hyprctl", "monitors", "-j"], timeout=2).decode()
                                monitors = json.loads(out)
                            except (OSError, ValueError, subprocess.SubprocessError):
                                subprocess.Popen(["notify-send", "Wallpaper", "Could not read active workspaces"])
                                return

                            for mon in monitors:
                                active = mon.get("activeWorkspace", {})
                                identifier, name = active.get("id"), active.get("name", "")
                                if isinstance(identifier, int) and identifier > 0:
                                    workspace = str(identifier)
                                elif name and not name.startswith("special:"):
                                    workspace = "name:" + name
                                else:
                                    continue
                                subprocess.Popen(["bash", SET_WALL_SCRIPT, workspace, mon["name"], path_to_apply])

                            subprocess.Popen(["notify-send", "ArchEclipse Wallpaper", f"Обои применены: {os.path.basename(path_to_apply)}"])
                            window.close()
                        return on_click

                    btn.connect("clicked", make_apply_handler(p))
                    gallery_box.append(btn)
                    return False

                GLib.idle_add(add_slice_ui)

        threading.Thread(target=populate_slices, daemon=True).start()

        window.set_child(main_box)
        window.present()


if __name__ == "__main__":
    app = ArchVerticalSliceSwitcher()
    app.run(sys.argv)
