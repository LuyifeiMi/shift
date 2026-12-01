"""Build the itch.io cover (630x500) and copy the chosen screenshots into ../itch/.

    godot --path . -- --capture SHOTS_DIR        # English screenshots (default language)
    python tools/make_itch_assets.py SHOTS_DIR
"""
import os
import shutil
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "..", "itch")
SERIF = os.path.join(ROOT, "assets", "fonts", "NotoSerifSC-Bold-Subset.otf")
SANS = os.path.join(ROOT, "assets", "fonts", "NotoSansSC-Subset.otf")
DISPLAY = os.path.join(ROOT, "assets", "fonts", "AstroVision.ttf")
SHOTS = [
    ("title", "1-title"),
    ("seal_spring_closed", "2-seal"),
    ("firefly_guide", "3-firefly"),
    ("rebirth", "4-rebirth"),
    ("ending", "5-ending"),
]


def cover():
    art = Image.open(os.path.join(ROOT, "assets", "art", "v2", "title.png")).convert("RGB")
    w, h = art.size
    crop_w = int(h * 630 / 500)
    art = art.crop((w - crop_w, 0, w, h)).resize((630, 500), Image.LANCZOS)
    # Darken the left side so the title reads.
    shade = Image.new("L", (630, 500))
    px = shade.load()
    for x in range(630):
        for y in range(500):
            left = max(0, 210 - x * 0.55) * (0.55 + 0.45 * (1 - y / 500))
            bottom = min(200, max(0, (y - 380) * 1.8)) * max(0.35, 1 - x / 700)
            px[x, y] = int(max(left, bottom))
    dark = Image.new("RGB", (630, 500), (10, 24, 27))
    art = Image.composite(dark, art, shade)
    draw = ImageDraw.Draw(art)
    paper = (231, 232, 206)
    gold = (198, 184, 137)
    title = ImageFont.truetype(DISPLAY, 70)
    sub = ImageFont.truetype(DISPLAY, 28)
    small = ImageFont.truetype(SANS, 16)
    # A soft dark halo behind the lettering so it reads over the lit tree.
    glow = Image.new("RGBA", (630, 500), (0, 0, 0, 0))
    halo = ImageDraw.Draw(glow)
    halo.text((34, 40), "Seasonling", font=title, fill=(0, 0, 0, 210))
    halo.text((38, 128), "A Forest Remembers", font=sub, fill=(0, 0, 0, 230))
    halo.text((38, 172), "季芽 · 四季回响", font=small, fill=(0, 0, 0, 200))
    blurred = glow.filter(ImageFilter.GaussianBlur(7))
    art.paste(blurred, (0, 0), blurred)
    art.paste(blurred, (0, 0), blurred)
    draw.text((34, 40), "Seasonling", font=title, fill=paper)
    draw.text((38, 128), "A Forest Remembers", font=sub, fill=gold)
    draw.text((38, 172), "季芽 · 四季回响", font=small, fill=(190, 204, 184))
    draw.text((38, 440), "Tear the seasons open — or rest, and leave the way", font=small, fill=paper)
    draw.text((38, 462), "open for the next generation.", font=small, fill=paper)
    art.save(os.path.join(OUT, "cover.png"))


def main():
    os.makedirs(os.path.join(OUT, "screenshots"), exist_ok=True)
    cover()
    if len(sys.argv) > 1:
        for name, target in SHOTS:
            src = os.path.join(sys.argv[1], name + ".png")
            if os.path.exists(src):
                shutil.copy(src, os.path.join(OUT, "screenshots", target + ".png"))
    print("wrote", os.path.abspath(OUT))


if __name__ == "__main__":
    main()
