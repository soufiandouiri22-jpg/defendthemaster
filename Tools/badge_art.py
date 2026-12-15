#!/usr/bin/env python3
"""Builds the game's badges' icons (Config.Badges), in two sets.

The painted set, from the drawings in Art/Badges/source: each badge was drawn whole (Cursor GenerateImage, 1024
square: a gold ring with laurels on a dark ground and its emblem), but for Welcome: there the game's own logo
(Docs/Designs/Logo/dtm_logo_main.png) is laid on an empty ring without laurels (welcome_base.jpg; the logo has its
own), so its letters are the logo's own. Each comes out as Art/Badges/<name>.png.

The store set, as the Robux products' icons on the game page's store (Tools/ui_textures.py product_ground): one icon
in the game's icon style on a dark ground of the badge's own colour with a thin gold ring and a few sparkles. The
icons are the menu's trophy, the Gladiator rank's emblem (Art/Icons/keyed/Crests) for Ranked, and else drawn alone on
magenta (Cursor GenerateImage with the game's icons as the style: the serpent key, the level-10 mastery crest without
its glow and with its number), Art/Badges/v2/keyed, and keyed (Tools/key_icons.py) into Art/Badges/v2/icons. Each comes
out as Art/Badges/v2/<name>.png.

Both are 512 square, as Roblox asks for a badge's icon; Roblox cuts it to the circle inside the square, which holds
the whole ring. The preview (.local/badges/preview.png, preview_v2.png) shows every icon cut to that circle, large and
at 64 pixels, as the game's page and a player's inventory show them.

    python3 Tools/badge_art.py          # the painted set
    python3 Tools/badge_art.py store    # the store set
"""

from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / "Art" / "Badges" / "source"
OUT = ROOT / "Art" / "Badges"
PREVIEW = ROOT / ".local" / "badges"
LOGO = ROOT / "Docs" / "Designs" / "Logo" / "dtm_logo_main.png"
STORE = OUT / "v2"

SIZE = 512
BADGES = ["welcome", "early_fighter", "first_victory", "master_slayer", "serpent_tamer", "master_of", "ranked_ready"]
# The logo's width on the ring, as a share of the square, and its middle's height.
LOGO_WIDTH, LOGO_MIDDLE = 0.84, 0.5

# The store set's icon per badge (else Art/Badges/v2/icons/<name>.png) and its ground: the colour in the middle, at
# the edge, and of the glow behind the icon.
STORE_ICONS = {
    "first_victory": ROOT / "Art" / "Icons" / "Menu" / "trophy.png",
}
GROUNDS = {
    "welcome": ((92, 40, 160), (28, 10, 52), (214, 150, 255)),
    "early_fighter": ((32, 64, 150), (8, 14, 44), (140, 180, 255)),
    "first_victory": ((18, 120, 96), (4, 34, 28), (140, 255, 210)),
    "master_slayer": ((160, 26, 34), (44, 6, 10), (255, 140, 110)),
    "serpent_tamer": ((60, 50, 170), (16, 12, 52), (170, 160, 255)),
    "master_of": ((20, 110, 130), (4, 30, 40), (150, 230, 255)),
    "ranked_ready": ((180, 70, 20), (50, 16, 4), (255, 190, 110)),
}
# The ring's radius and width and the farthest the icon reaches from the middle, as shares of the square's half (the
# products' 119, 3 and 104 of 128).
RING, RING_WIDTH, REACH = 119 / 128, 3 / 128, 104 / 128
# Sparkles as (x, y, radius) in shares of the square, the first the brightest.
SPARKLES = [(0.2, 0.24, 0.06), (0.8, 0.3, 0.045), (0.78, 0.8, 0.035)]


def welcome() -> Image.Image:
    base = Image.open(SOURCE / "welcome_base.jpg").convert("RGBA")
    logo = Image.open(LOGO).convert("RGBA")
    width = round(base.width * LOGO_WIDTH)
    height = round(logo.height * width / logo.width)
    logo = logo.resize((width, height), Image.LANCZOS)
    at = ((base.width - width) // 2, round(base.height * LOGO_MIDDLE - height / 2))
    base.alpha_composite(logo, at)
    return base.convert("RGB")


def drawing(name: str) -> Image.Image:
    if name == "welcome":
        return welcome()
    return Image.open(SOURCE / f"{name}.jpg").convert("RGB")


def sparkle(draw: ImageDraw.ImageDraw, x: float, y: float, r: float, alpha: int):
    """A four-pointed star, its waist a fifth of its reach, as the products'."""
    w = r * 0.2
    points = [(x, y - r), (x + w, y - w), (x + r, y), (x + w, y + w), (x, y + r), (x - w, y + w), (x - r, y), (x - w, y - w)]
    draw.polygon(points, fill=(255, 250, 235, alpha))


def ground(name: str) -> Image.Image:
    middle, edge, glow = (np.array(c, np.float32) / 255 for c in GROUNDS[name])
    n = SIZE
    y, x = np.mgrid[0:n, 0:n].astype(np.float32) + 0.5
    t = np.clip(np.hypot(x - n / 2, y - n * 0.45) / (n * 0.62), 0, 1)[..., None]
    rgb = middle * (1 - t) + edge * t
    r = np.hypot(x - n / 2, y - n / 2)
    light = (np.exp(-((r / (n * 0.26)) ** 2)) * 0.5)[..., None]
    rgb = rgb * (1 - light) + glow * light
    ring = np.clip(RING_WIDTH * n / 2 - np.abs(r - RING * n / 2) + 0.5, 0, 1)[..., None] * 0.75
    rgb = rgb * (1 - ring) + np.array([255, 206, 90], np.float32) / 255 * ring
    image = Image.fromarray((np.clip(rgb, 0, 1) * 255).round().astype(np.uint8)).convert("RGBA")
    scale = 4
    stars = Image.new("RGBA", (n * scale, n * scale), (0, 0, 0, 0))
    draw = ImageDraw.Draw(stars)
    for k, (sx, sy, sr) in enumerate(SPARKLES):
        sparkle(draw, sx * n * scale, sy * n * scale, sr * n * scale, 230 if k == 0 else 180)
    image.alpha_composite(stars.resize((n, n), Image.LANCZOS))
    return image


def store_icon(name: str) -> Image.Image:
    """The badge's icon scaled about its middle so its farthest drawn pixel lies REACH from the square's middle."""
    path = STORE_ICONS.get(name, STORE / "icons" / f"{name}.png")
    icon = Image.open(path).convert("RGBA")
    alpha = np.asarray(icon)[..., 3] > 128
    ys, xs = np.nonzero(alpha)
    cx, cy = (xs.min() + xs.max() + 1) / 2, (ys.min() + ys.max() + 1) / 2
    far = np.hypot(xs + 0.5 - cx, ys + 0.5 - cy).max()
    scale = REACH * SIZE / 2 / far
    size = (round(icon.width * scale), round(icon.height * scale))
    icon = icon.resize(size, Image.LANCZOS)
    placed = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    placed.alpha_composite(icon, (round(SIZE / 2 - cx * scale), round(SIZE / 2 - cy * scale)))
    return placed


def store(name: str) -> Image.Image:
    image = ground(name)
    image.alpha_composite(store_icon(name))
    return image.convert("RGB")


def circled(image: Image.Image, size: int) -> Image.Image:
    small = image.resize((size, size), Image.LANCZOS).convert("RGBA")
    mask = Image.new("L", (size * 4, size * 4), 0)
    ImageDraw.Draw(mask).ellipse((0, 0, size * 4 - 1, size * 4 - 1), fill=255)
    small.putalpha(mask.resize((size, size), Image.LANCZOS))
    return small


def main(store_set: bool) -> None:
    out = STORE if store_set else OUT
    preview = PREVIEW / ("preview_v2.png" if store_set else "preview.png")
    out.mkdir(parents=True, exist_ok=True)
    preview.parent.mkdir(parents=True, exist_ok=True)
    large, small, gap = 256, 64, 24
    sheet = Image.new("RGBA", (len(BADGES) * (large + gap) + gap, large + small + 3 * gap), (245, 245, 245, 255))
    for i, name in enumerate(BADGES):
        icon = store(name) if store_set else drawing(name).resize((SIZE, SIZE), Image.LANCZOS)
        icon.save(out / f"{name}.png")
        x = gap + i * (large + gap)
        sheet.alpha_composite(circled(icon, large), (x, gap))
        sheet.alpha_composite(circled(icon, small), (x + (large - small) // 2, large + 2 * gap))
        print(f"{name}.png")
    sheet.convert("RGB").save(preview)
    print(f"preview: {preview.relative_to(ROOT)}")


if __name__ == "__main__":
    main(sys.argv[1:] == ["store"])
