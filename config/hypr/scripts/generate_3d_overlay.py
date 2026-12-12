import os
from PIL import Image, ImageDraw, ImageFilter

def create_parallax_overlay():
    width, height = 1920, 1080
    image = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)
    
    # Draw floating glowing sci-fi geometry / particles
    # Glowing neon cyan & purple corners and particle dust
    cyan = (0, 240, 255, 180)
    purple = (180, 0, 255, 160)
    
    # Corner HUD accents
    # Top-left HUD box
    draw.rectangle([40, 40, 260, 45], fill=cyan)
    draw.rectangle([40, 40, 45, 160], fill=cyan)
    
    # Top-right HUD box
    draw.rectangle([width - 260, 40, width - 40, 45], fill=purple)
    draw.rectangle([width - 45, 40, width - 40, 160], fill=purple)
    
    # Bottom-left HUD box
    draw.rectangle([40, height - 160, 45, height - 40], fill=purple)
    draw.rectangle([40, height - 45, 260, height - 40], fill=purple)
    
    # Bottom-right HUD box
    draw.rectangle([width - 45, height - 160, width - 40, height - 40], fill=cyan)
    draw.rectangle([width - 260, height - 45, width - 40, height - 40], fill=cyan)
    
    # Center floating ring accent
    cx, cy = width // 2, height // 2
    r = 320
    draw.ellipse([cx - r, cy - r, cx + r, cy + r], outline=(0, 240, 255, 70), width=2)
    draw.ellipse([cx - r - 20, cy - r - 20, cx + r + 20, cy + r + 20], outline=(180, 0, 255, 50), width=1)
    
    # Add subtle floating particle stars
    import random
    random.seed(42)
    for _ in range(120):
        px = random.randint(100, width - 100)
        py = random.randint(100, height - 100)
        pr = random.randint(2, 5)
        alpha = random.randint(100, 230)
        col = (0, 240, 255, alpha) if random.random() > 0.5 else (220, 100, 255, alpha)
        draw.ellipse([px - pr, py - pr, px + pr, py + pr], fill=col)
        
    os.makedirs(os.path.expanduser("~/Pictures/Wallpapers"), exist_ok=True)
    out_path = os.path.expanduser("~/Pictures/Wallpapers/__3d_parallax_overlay.png")
    image.save(out_path, "PNG")
    print("Overlay saved to:", out_path)

if __name__ == "__main__":
    create_parallax_overlay()
