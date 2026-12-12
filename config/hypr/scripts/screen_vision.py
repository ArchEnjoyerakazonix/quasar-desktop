#!/usr/bin/env python3
import os
import sys
import json
import base64
import subprocess
import urllib.request
import threading

import gi
gi.require_version("Gtk", "4.0")
gi.require_version("Gdk", "4.0")
try:
    gi.require_version("Gtk4LayerShell", "1.0")
    from gi.repository import Gtk4LayerShell as LayerShell
    HAS_LAYER_SHELL = True
except Exception:
    HAS_LAYER_SHELL = False

from gi.repository import Gtk, Gdk, GLib, Pango

# 1. Load GEMINI_API_KEY from ~/Jarvis/.env if missing from environment
def get_api_key():
    api_key = os.environ.get("GEMINI_API_KEY")
    if api_key:
        return api_key
    env_file = os.path.expanduser("~/Jarvis/.env")
    if os.path.exists(env_file):
        with open(env_file, "r", encoding="utf-8") as f:
            for line in f:
                line = line.strip()
                if line.startswith("GEMINI_API_KEY="):
                    return line.split("=", 1)[1].strip('"\'')
    return None

# 2. Capture Region / Full Screen
def capture_screenshot():
    img_path = "/tmp/screen_vision_capture.png"
    if os.path.exists(img_path):
        os.remove(img_path)

    # Use slurp for region selection
    try:
        geometry = subprocess.check_output(["slurp"], stderr=subprocess.DEVNULL).decode("utf-8").strip()
    except Exception:
        geometry = ""

    if geometry:
        cmd = ["grim", "-g", geometry, img_path]
    else:
        cmd = ["grim", img_path]

    try:
        subprocess.run(cmd, check=True)
    except Exception as e:
        print(f"Error taking screenshot: {e}")
        return None

    if os.path.exists(img_path) and os.path.getsize(img_path) > 0:
        return img_path
    return None

# 3. Query Gemini 2.0 Flash API
def query_gemini_vision(img_path, api_key):
    with open(img_path, "rb") as f:
        img_bytes = f.read()
    b64_img = base64.b64encode(img_bytes).decode("utf-8")

    models = ["gemini-2.0-flash", "gemini-2.0-flash-lite", "gemini-1.5-flash"]
    prompt_text = (
        "Ты — идеальный ассистент с мультимодальным зрением. Проанализируй данный скриншот. "
        "Если на нём код или ошибка — объясни причину и дай решение. "
        "Если текст или интерфейс — кратко и чётко переведи или объясни суть на русском языке. "
        "Пиши структурированно, профессионально и лаконично."
    )

    for model_name in models:
        url = f"https://generativelanguage.googleapis.com/v1beta/models/{model_name}:generateContent?key={api_key}"
        payload = {
            "contents": [
                {
                    "parts": [
                        {"text": prompt_text},
                        {
                            "inline_data": {
                                "mime_type": "image/png",
                                "data": b64_img
                            }
                        }
                    ]
                }
            ]
        }
        headers = {"Content-Type": "application/json"}
        req = urllib.request.Request(url, data=json.dumps(payload).encode("utf-8"), headers=headers)

        try:
            with urllib.request.urlopen(req, timeout=30) as resp:
                data = json.loads(resp.read().decode("utf-8"))
                text = data["candidates"][0]["content"]["parts"][0]["text"]
                return text
        except Exception as e:
            print(f"Model {model_name} failed: {e}, trying next fallback...")
            continue

    return "❌ Ошибка вызова Gemini Vision (все модели исчерпали лимит запросов 429). Попробуйте через минуту."

# 4. GTK4 Vision Popup Window
class VisionWindow(Gtk.Window):
    def __init__(self, app, result_text, img_path):
        super().__init__(application=app, title="Gemini Vision Analysis")
        self.set_default_size(700, 500)
        self.set_resizable(True)

        if HAS_LAYER_SHELL:
            LayerShell.init_for_window(self)
            LayerShell.set_layer(self, LayerShell.Layer.TOP)
            LayerShell.set_anchor(self, LayerShell.Edge.TOP, False)
            LayerShell.set_anchor(self, LayerShell.Edge.BOTTOM, False)
            LayerShell.set_anchor(self, LayerShell.Edge.LEFT, False)
            LayerShell.set_anchor(self, LayerShell.Edge.RIGHT, False)
            LayerShell.set_keyboard_mode(self, LayerShell.KeyboardMode.ON_DEMAND)

        # Styling
        css_provider = Gtk.CssProvider()
        css_code = """
            window {
                background-color: rgba(22, 22, 30, 0.92);
                border: 2px solid rgba(0, 240, 255, 0.4);
                border-radius: 18px;
            }
            .title-label {
                font-family: 'Outfit', 'Inter', sans-serif;
                font-size: 18px;
                font-weight: bold;
                color: #00f0ff;
            }
            .content-text {
                font-family: 'Inter', 'Roboto', sans-serif;
                font-size: 14px;
                color: #c0caf5;
            }
            button {
                background-color: rgba(122, 162, 247, 0.2);
                color: #7aa2f7;
                border: 1px solid rgba(122, 162, 247, 0.5);
                border-radius: 10px;
                padding: 8px 16px;
                font-weight: bold;
            }
            button:hover {
                background-color: rgba(122, 162, 247, 0.4);
                color: #ffffff;
            }
            .close-btn {
                background-color: rgba(247, 118, 142, 0.2);
                color: #f7768e;
                border-color: rgba(247, 118, 142, 0.5);
            }
            .close-btn:hover {
                background-color: rgba(247, 118, 142, 0.4);
                color: #ffffff;
            }
        """
        css_provider.load_from_data(css_code.encode("utf-8"))
        Gtk.StyleContext.add_provider_for_display(
            Gdk.Display.get_default(),
            css_provider,
            Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION
        )

        main_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=12)
        main_box.set_margin_top(20)
        main_box.set_margin_bottom(20)
        main_box.set_margin_start(24)
        main_box.set_margin_end(24)
        self.set_child(main_box)

        # Header
        header_box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=12)
        title = Gtk.Label(label="👁️ Gemini 2.0 Flash Screen Vision")
        title.add_css_class("title-label")
        header_box.append(title)

        main_box.append(header_box)

        # Scrollable Text Area
        scroll = Gtk.ScrolledWindow()
        scroll.set_vexpand(True)

        self.text_view = Gtk.TextView()
        self.text_view.set_editable(False)
        self.text_view.set_wrap_mode(Gtk.WrapMode.WORD_CHAR)
        self.text_view.add_css_class("content-text")
        self.text_view.set_margin_top(8)
        self.text_view.set_margin_bottom(8)
        self.text_view.set_margin_start(8)
        self.text_view.set_margin_end(8)

        buffer = self.text_view.get_buffer()
        buffer.set_text(result_text)

        scroll.set_child(self.text_view)
        main_box.append(scroll)

        # Action Buttons
        btn_box = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=12)
        btn_box.set_halign(Gtk.Align.END)

        copy_btn = Gtk.Button(label="📋 Копировать ответ")
        copy_btn.connect("clicked", lambda b: self.copy_to_clipboard(result_text))
        btn_box.append(copy_btn)

        close_btn = Gtk.Button(label="✕ Закрыть")
        close_btn.add_css_class("close-btn")
        close_btn.connect("clicked", lambda b: self.close())
        btn_box.append(close_btn)

        main_box.append(btn_box)

    def copy_to_clipboard(self, text):
        clipboard = self.get_display().get_clipboard()
        clipboard.set(text)
        subprocess.run(["notify-send", "-a", "Jarvis Vision", "📋 Текст скопирован в буфер обмена!"])

def main():
    api_key = get_api_key()
    if not api_key:
        subprocess.run(["notify-send", "-u", "critical", "Jarvis Vision", "❌ GEMINI_API_KEY не найден в ~/Jarvis/.env"])
        sys.exit(1)

    subprocess.run(["notify-send", "-a", "Jarvis Vision", "📸 Выберите область экрана для анализа..."])

    img_path = capture_screenshot()
    if not img_path:
        sys.exit(0)

    subprocess.run(["notify-send", "-a", "Jarvis Vision", "⚡ Анализирую скриншот с помощью Gemini 2.0 Flash..."])

    # Run query in background thread
    result_container = {"text": ""}

    def worker():
        result_container["text"] = query_gemini_vision(img_path, api_key)

    t = threading.Thread(target=worker)
    t.start()
    t.join()

    # Launch GTK UI
    app = Gtk.Application(application_id="org.jarvis.screenvision")

    def on_activate(app_inst):
        win = VisionWindow(app_inst, result_container["text"], img_path)
        win.present()

    app.connect("activate", on_activate)
    app.run(None)

if __name__ == "__main__":
    main()
