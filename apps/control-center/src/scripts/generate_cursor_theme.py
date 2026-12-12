#!/usr/bin/env python3
import sys
import os
import struct
from PIL import Image, ImageDraw, ImageColor

def hex_to_rgba(hex_str, default=(255, 255, 255, 255)):
    try:
        c = ImageColor.getrgb(hex_str)
        if len(c) == 3:
            return (c[0], c[1], c[2], 255)
        return c
    except Exception:
        return default

def draw_cursor(shape, fill_hex, outline_hex, size):
    scale = size / 24.0
    w = size
    h = size
    img = Image.new('RGBA', (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    fill = hex_to_rgba(fill_hex, (255, 255, 255, 255))
    outline = hex_to_rgba(outline_hex, (0, 0, 0, 255))
    outline_width = max(1, int(round(1.6 * scale)))

    if shape == 'classic':
        # Sharp classic X11 pointer
        pts = [
            (0, 0),
            (0, int(18 * scale)),
            (int(4 * scale), int(14 * scale)),
            (int(8 * scale), int(22 * scale)),
            (int(11 * scale), int(21 * scale)),
            (int(7 * scale), int(13 * scale)),
            (int(13 * scale), int(13 * scale)),
        ]
        xhot, yhot = 0, 0
        draw.polygon(pts, fill=fill, outline=outline, width=outline_width)
    elif shape == 'dot':
        r = max(2, int(round(5.5 * scale)))
        cx, cy = size // 2, size // 2
        draw.ellipse([cx - r, cy - r, cx + r, cy + r], fill=fill, outline=outline, width=outline_width)
        xhot, yhot = cx, cy
    elif shape == 'crosshair':
        cx, cy = size // 2, size // 2
        arm = int(8 * scale)
        gap = int(2 * scale)
        xhot, yhot = cx, cy
        draw.line([(cx - arm, cy), (cx - gap, cy)], fill=outline, width=outline_width + 1)
        draw.line([(cx + gap, cy), (cx + arm, cy)], fill=outline, width=outline_width + 1)
        draw.line([(cx, cy - arm), (cx, cy - gap)], fill=outline, width=outline_width + 1)
        draw.line([(cx, cy + gap), (cx, cy + arm)], fill=outline, width=outline_width + 1)
        draw.line([(cx - arm, cy), (cx - gap, cy)], fill=fill, width=outline_width)
        draw.line([(cx + gap, cy), (cx + arm, cy)], fill=fill, width=outline_width)
        draw.line([(cx, cy - arm), (cx, cy - gap)], fill=fill, width=outline_width)
        draw.line([(cx, cy + gap), (cx, cy + arm)], fill=fill, width=outline_width)
        draw.ellipse([cx - 1, cy - 1, cx + 1, cy + 1], fill=fill)
    else: # modern
        pts = [
            (int(1 * scale), int(1 * scale)),
            (int(1 * scale), int(19 * scale)),
            (int(5 * scale), int(15 * scale)),
            (int(9 * scale), int(22 * scale)),
            (int(12 * scale), int(20 * scale)),
            (int(8 * scale), int(14 * scale)),
            (int(14 * scale), int(14 * scale)),
        ]
        xhot, yhot = int(1 * scale), int(1 * scale)
        draw.polygon(pts, fill=fill, outline=outline, width=outline_width)

    # BGRA byte order premultiplied for Xcursor
    r_ch, g_ch, b_ch, a_ch = img.split()
    bgra = Image.merge('RGBA', (b_ch, g_ch, r_ch, a_ch))
    return (w, h, xhot, yhot, bgra.tobytes(), img)

def pack_xcursor(sizes_data):
    magic = b'Xcur'
    header_size = 16
    version = 0x10000
    ntoc = len(sizes_data)
    header = struct.pack('<4sIII', magic, header_size, version, ntoc)
    toc_size = ntoc * 12
    offset = header_size + toc_size
    chunks = []
    toc = []
    for w, h, xhot, yhot, pixels in sizes_data:
        subtype = w
        chunk_header = struct.pack('<IIIIIIIII', 36, 0xfffd0002, subtype, 1, w, h, xhot, yhot, 0)
        chunk = chunk_header + pixels
        chunks.append(chunk)
        toc.append(struct.pack('<III', 0xfffd0002, subtype, offset))
        offset += len(chunk)
    return header + b''.join(toc) + b''.join(chunks)

def main():
    if len(sys.argv) < 5:
        print("Usage: generate_cursor_theme.py <theme_dir> <shape> <fill_color> <outline_color> [preview_png_path] [preview_size]")
        sys.exit(1)

    theme_dir = os.path.abspath(sys.argv[1])
    shape = sys.argv[2]
    fill_color = sys.argv[3]
    outline_color = sys.argv[4]

    preview_path = sys.argv[5] if len(sys.argv) > 5 else None
    preview_size = int(sys.argv[6]) if len(sys.argv) > 6 else 24

    cursors_dir = os.path.join(theme_dir, "cursors")
    os.makedirs(cursors_dir, exist_ok=True)

    sizes = [16, 24, 32, 48, 64]
    cursor_records = []
    for sz in sizes:
        w, h, xhot, yhot, bgra_bytes, pil_img = draw_cursor(shape, fill_color, outline_color, sz)
        cursor_records.append((w, h, xhot, yhot, bgra_bytes))
        if preview_path and sz == preview_size:
            os.makedirs(os.path.dirname(preview_path), exist_ok=True)
            pil_img.save(preview_path, "PNG")

    xcursor_blob = pack_xcursor(cursor_records)

    # Standard primary cursor file
    primary_name = "left_ptr"
    primary_path = os.path.join(cursors_dir, primary_name)
    with open(primary_path, 'wb') as f:
        f.write(xcursor_blob)

    # Common aliases
    aliases = [
        "default", "arrow", "top_left_arrow", "pointer",
        "right_ptr", "crosshair", "dnd-none", "dnd-move", "dnd-copy",
        "hand2", "text", "xterm", "wait", "watch", "cross",
        "00008160000006810000408080010102"
    ]
    for alias in aliases:
        target = os.path.join(cursors_dir, alias)
        if target != primary_path:
            try:
                if os.path.islink(target) or os.path.exists(target):
                    os.unlink(target)
                os.symlink(primary_name, target)
            except Exception:
                with open(target, 'wb') as f:
                    f.write(xcursor_blob)

    # Write index.theme
    index_theme = os.path.join(theme_dir, "index.theme")
    with open(index_theme, 'w') as f:
        f.write("[Icon Theme]\n")
        f.write("Name=Quasar-Custom\n")
        f.write("Comment=User Customized Dynamic Cursor Theme\n")
        f.write("Inherits=Bibata-Modern-Classic,breeze_cursors,Adwaita,hicolor\n")

    print(f"Successfully generated cursor theme at {theme_dir}")

if __name__ == "__main__":
    main()
