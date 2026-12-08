#!/usr/bin/env python3
"""Builds the ranked emblems' layers (each tier's Crest in Config.Ranked.Tiers, Widgets.badge) from the drawings in Art/Icons/keyed/Crests,
and checks them.

Each tier was drawn whole once (full_NN_<tier>.jpg, Cursor GenerateImage on a flat key colour, as every icon), and for
the tiers with wings or a crown the same drawing again with only those parts (layer_NN_wings.jpg, layer_NN_crown.jpg)
and without them (layer_NN_body.jpg). A redrawn part is never exactly where it was in the whole drawing, so each one is
keyed (Tools/key_icons.py) and fitted onto the whole one: matched features give a scale and a shift, refined by trying
small steps around them until the part's visible pixels match the drawing best. Then:
- body_NN.png: the frame, gem and everything else that stays still, on the tier's square (the whole drawing's bounds
  with a margin), SIZE pixels;
- wing_NN_r.png and wing_NN_l.png: the right wing on a square centred on its root (where it turns), and its mirror,
  so both wings turn the same way round their roots; the left one is the right one mirrored for an exact symmetry;
- crown_NN.png: the crown on a square of its own, cut out so it can drop onto the frame;
- shine_NN.png: the body's and crown's outline in white, small, for the light that sweeps over the emblem;
- layout.json: per tier where the wings' roots and the crown sit on the square and how large they are, and where the
  gem is (GEMS, read off each drawing) for its glow, as fractions of the square;
- fx_glow, fx_rays and fx_ring.png: the emblems' light, white, for the game to tint.
Each tier's Crest in Config.Ranked.Tiers holds the same numbers; --check compares them with layout.json.

Checks, printed per tier and failed when off: how much of the rebuilt emblem (the layers put together from the
numbers) covers the whole drawing and how much lies outside it, how far its colours are from the drawing's where both
are drawn, key_icons' edge check on every layer, and the preview sheet (.local/crests/layers.png) shows the drawing,
the rebuilt emblem, and the rebuilt one with the wings' roots and the gem marked.

    python3 Tools/rank_crests.py            # build Art/Icons/Crests and the preview
    python3 Tools/rank_crests.py --check    # compare Config.Ranked.Tiers' Crests with layout.json
"""

from __future__ import annotations

import json
import re
import sys
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

sys.path.insert(0, str(Path(__file__).resolve().parent))
from key_icons import bleed, check_one, key  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
DRAWINGS = ROOT / "Art" / "Icons" / "keyed" / "Crests"
OUT = ROOT / "Art" / "Icons" / "Crests"
PREVIEW = ROOT / ".local" / "crests"
CONFIG = ROOT / "src" / "shared" / "Config.luau"

TIERS = ["recruit", "squire", "gladiator", "knight", "champion", "warlord", "titan", "legend", "sunborn", "master"]
SIZE = 512
WING_SCALE = 0.75
SHINE = 256
MARGIN = 0.04
# A fitted part must cover this share of the drawing and lie at most this share outside it, and its visible colours
# may differ from the drawing's by at most this much on average (0 to 255).
COVER = 0.97
OUTSIDE = 0.03
COLOUR = 22.0
# The gem's middle and half its height in the whole drawing's pixels (1024 square), read off each drawing: no
# measure found it in all ten (the bronze, orange and white gems are the frame's own colours), and the preview marks
# it to check.
GEMS = {
    "recruit": (510, 502, 195),
    "squire": (512, 517, 205),
    "gladiator": (515, 515, 202),
    "knight": (510, 535, 165),
    "champion": (512, 532, 177),
    "warlord": (512, 510, 190),
    "titan": (515, 565, 170),
    "legend": (512, 552, 172),
    "sunborn": (512, 560, 170),
    "master": (512, 540, 160),
}


def load(path: Path) -> np.ndarray:
    rgb = np.asarray(Image.open(path).convert("RGB"), dtype=np.float32)
    rgba = key(rgb)
    alpha = rgba[..., 3] > 10
    labels, n = ndimage.label(alpha, structure=np.ones((3, 3)))
    if n > 1:
        sizes = ndimage.sum(alpha, labels, range(1, n + 1))
        rgba[..., 3] *= np.isin(labels, 1 + np.nonzero(sizes >= 0.002 * sizes.max())[0])
    return rgba


def grey(rgba: np.ndarray) -> np.ndarray:
    g = cv2.cvtColor(rgba[..., :3].astype(np.uint8), cv2.COLOR_RGB2GRAY)
    return np.where(rgba[..., 3] > 128, g, 0).astype(np.uint8)


def warp(rgba: np.ndarray, m: np.ndarray, shape: tuple[int, int]) -> np.ndarray:
    a = rgba[..., 3:4] / 255.0
    pre = np.dstack([rgba[..., :3] * a, rgba[..., 3:4]]).astype(np.float32)
    out = cv2.warpAffine(pre, m, (shape[1], shape[0]), flags=cv2.INTER_LINEAR, borderValue=(0, 0, 0, 0))
    alpha = np.clip(out[..., 3], 0, 255)
    colour = out[..., :3] / np.maximum(alpha[..., None] / 255.0, 1e-3)
    return np.dstack([np.clip(colour, 0, 255), alpha]).astype(np.float32)


def similarity(scale: float, tx: float, ty: float) -> np.ndarray:
    return np.array([[scale, 0, tx], [0, scale, ty]], dtype=np.float32)


def score(part: np.ndarray, whole: np.ndarray) -> float:
    """How well a placed part matches the drawing: its pixels on the drawing that have the drawing's colour, less
    those off the drawing."""
    on = part[..., 3] > 200
    if not on.any():
        return -1e9
    drawn = whole[..., 3] > 128
    close = np.abs(part[..., :3] - whole[..., :3]).mean(axis=2) < 30
    return float((on & drawn & close).sum() - 3 * (on & ~drawn).sum())


def fit(part: np.ndarray, whole: np.ndarray) -> np.ndarray:
    """The scale and shift that put `part` where it is in `whole`."""
    orb = cv2.ORB_create(4000)
    kp1, d1 = orb.detectAndCompute(grey(part), None)
    kp2, d2 = orb.detectAndCompute(grey(whole), None)
    m = similarity(1, 0, 0)
    if d1 is not None and d2 is not None:
        matches = cv2.BFMatcher(cv2.NORM_HAMMING, crossCheck=True).match(d1, d2)
        if len(matches) >= 8:
            src = np.float32([kp1[x.queryIdx].pt for x in matches])
            dst = np.float32([kp2[x.trainIdx].pt for x in matches])
            found, _ = cv2.estimateAffinePartial2D(src, dst, method=cv2.RANSAC, ransacReprojThreshold=4)
            if found is not None:
                scale = float(np.hypot(found[0, 0], found[1, 0]))
                m = similarity(scale, float(found[0, 2]), float(found[1, 2]))
    # Refine on a quarter of the size: scale, then shift, in shrinking steps around the best so far.
    small = 4
    part_s = cv2.resize(part, (part.shape[1] // small, part.shape[0] // small), interpolation=cv2.INTER_AREA)
    whole_s = cv2.resize(whole, (whole.shape[1] // small, whole.shape[0] // small), interpolation=cv2.INTER_AREA)
    scale, tx, ty = float(m[0, 0]), float(m[0, 2]) / small, float(m[1, 2]) / small

    def at(s, x, y):
        return score(warp(part_s, similarity(s, x, y), whole_s.shape[:2]), whole_s)

    best = at(scale, tx, ty)
    for step_s, step_t in ((0.04, 4.0), (0.02, 2.0), (0.01, 1.0), (0.005, 0.5), (0.0025, 0.25)):
        improved = True
        while improved:
            improved = False
            for ds, dx, dy in ((step_s, 0, 0), (-step_s, 0, 0), (0, step_t, 0), (0, -step_t, 0), (0, 0, step_t),
                               (0, 0, -step_t)):
                # Scaling keeps the part's middle in place, so a better scale is not undone by the shift.
                cx, cy = part_s.shape[1] / 2, part_s.shape[0] / 2
                s = scale + ds
                x = tx + dx - ds * cx
                y = ty + dy - ds * cy
                value = at(s, x, y)
                if value > best:
                    best, scale, tx, ty, improved = value, s, x, y, True
    return similarity(scale, tx * small, ty * small)


def over(a: np.ndarray, b: np.ndarray) -> np.ndarray:
    """`b` drawn over `a` (both straight RGBA 0 to 255)."""
    aa, ba = a[..., 3:4] / 255.0, b[..., 3:4] / 255.0
    alpha = ba + aa * (1 - ba)
    colour = (b[..., :3] * ba + a[..., :3] * aa * (1 - ba)) / np.maximum(alpha, 1e-3)
    return np.dstack([colour, alpha * 255])


def crop(rgba: np.ndarray, cx: float, cy: float, side: float, size: int) -> np.ndarray:
    """The square of `side` pixels centred on (cx, cy), scaled to `size`."""
    scale = size / side
    m = similarity(scale, size / 2 - cx * scale, size / 2 - cy * scale)
    return warp(rgba, m, (size, size))


def place(canvas: np.ndarray, img: np.ndarray, fx: float, fy: float, size: float) -> np.ndarray:
    """`img` drawn over `canvas` centred on (fx, fy) and `size` wide, all fractions of the canvas, as the game does."""
    side = canvas.shape[0]
    k = size * side / img.shape[0]
    m = similarity(k, fx * side - k * img.shape[1] / 2, fy * side - k * img.shape[0] / 2)
    return over(canvas, warp(img, m, canvas.shape[:2]))


def save(rgba: np.ndarray, path: Path):
    path.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray(bleed(np.clip(rgba, 0, 255).round().astype(np.uint8))).save(path)


def wing_root(wing: np.ndarray, body: np.ndarray) -> tuple[float, float]:
    """Where the right wing turns: the innermost part of it that shows beside the body, at its mean height (its
    shoulder; what lies further in is hidden behind the frame)."""
    shown = (wing[..., 3] > 128) & (body[..., 3] < 128)
    ys, xs = np.nonzero(shown)
    inner = xs <= xs.min() + 0.04 * (xs.max() - xs.min())
    return float(xs[inner].mean()), float(ys[inner].mean())


def build():
    OUT.mkdir(parents=True, exist_ok=True)
    PREVIEW.mkdir(parents=True, exist_ok=True)
    layout = {}
    rows = []
    failed = False
    for n, tier in enumerate(TIERS, start=1):
        tag = f"{n:02d}"
        whole = load(DRAWINGS / f"full_{tag}_{tier}.jpg")
        parts = {}
        for name in ("body", "wings", "crown"):
            path = DRAWINGS / f"layer_{tag}_{name}.jpg"
            if path.exists():
                part = load(path)
                parts[name] = warp(part, fit(part, whole), whole.shape[:2])
        body = parts.get("body", whole)

        ys, xs = np.nonzero(whole[..., 3] > 8)
        cx, cy = (xs.min() + xs.max()) / 2, (ys.min() + ys.max()) / 2
        side = max(xs.max() - xs.min(), ys.max() - ys.min()) * (1 + 2 * MARGIN)
        x0, y0 = cx - side / 2, cy - side / 2

        def frac(x, y):
            return (x - x0) / side, (y - y0) / side

        entry: dict = {}
        save(crop(body, cx, cy, side, SIZE), OUT / f"body_{tag}.png")
        rebuilt = crop(body, cx, cy, side, SIZE)
        shine = body.copy()

        if "wings" in parts:
            wings = parts["wings"]
            right = wings.copy()
            right[:, : int(round(cx)), 3] = 0
            rx, ry = wing_root(right, body)
            on = right[..., 3] > 8
            wy, wx = np.nonzero(on)
            reach = float(np.max(np.hypot(wx - rx, wy - ry))) * (1 + MARGIN)
            wing_side = 2 * reach
            wing_size = int(round(SIZE * WING_SCALE * wing_side / side))
            r_img = crop(right, rx, ry, wing_side, wing_size)
            l_img = r_img[:, ::-1].copy()
            save(r_img, OUT / f"wing_{tag}_r.png")
            save(l_img, OUT / f"wing_{tag}_l.png")
            fx, fy = frac(rx, ry)
            entry["Wing"] = {"X": round(fx, 4), "Y": round(fy, 4), "Size": round(wing_side / side, 4)}
            # Rebuilt from the numbers, as the game places them: the right wing round its root, the left mirrored.
            canvas = place(np.zeros((SIZE, SIZE, 4), np.float32), r_img, fx, fy, wing_side / side)
            canvas = place(canvas, l_img, 1 - fx, fy, wing_side / side)
            rebuilt = over(canvas, rebuilt)

        if "crown" in parts:
            crown = parts["crown"]
            on = crown[..., 3] > 8
            ky, kx = np.nonzero(on)
            ccx, ccy = (kx.min() + kx.max()) / 2, (ky.min() + ky.max()) / 2
            crown_side = max(kx.max() - kx.min(), ky.max() - ky.min()) * (1 + 2 * MARGIN)
            crown_size = int(round(SIZE * crown_side / side))
            c_img = crop(crown, ccx, ccy, crown_side, crown_size)
            save(c_img, OUT / f"crown_{tag}.png")
            fx, fy = frac(ccx, ccy)
            entry["Crown"] = {"X": round(fx, 4), "Y": round(fy, 4), "Size": round(crown_side / side, 4)}
            rebuilt = place(rebuilt, c_img, fx, fy, crown_side / side)
            shine = over(shine, crown)

        gx, gy, gr = GEMS[tier]
        fx, fy = frac(gx, gy)
        entry["Gem"] = {"X": round(fx, 4), "Y": round(fy, 4), "Size": round(2 * gr / side, 4)}

        white = crop(shine, cx, cy, side, SHINE)
        white[..., :3] = 255
        save(white, OUT / f"shine_{tag}.png")

        # Checks: the rebuilt emblem against the whole drawing on the same square.
        target = crop(whole, cx, cy, side, SIZE)
        drawn, built = target[..., 3] > 128, rebuilt[..., 3] > 128
        cover = float((drawn & built).sum() / max(drawn.sum(), 1))
        outside = float((built & ~drawn).sum() / max(built.sum(), 1))
        both = drawn & built
        colour = float(np.abs(target[..., :3] - rebuilt[..., :3]).mean(axis=2)[both].mean())
        problems = []
        if cover < COVER:
            problems.append(f"covers {cover:.3f}")
        if outside > OUTSIDE:
            problems.append(f"outside {outside:.3f}")
        if colour > COLOUR:
            problems.append(f"colour {colour:.1f}")
        for path in sorted(OUT.glob(f"*_{tag}*.png")):
            edge = check_one(np.asarray(Image.open(path).convert("RGBA")), glow=path.name.startswith("shine"))
            edge = [p for p in edge if not (path.name.startswith("wing") and p == "drawing on the border")]
            if edge:
                problems.append(f"{path.name}: {', '.join(edge)}")
        print(f"{tag} {tier:9s} cover {cover:.3f} outside {outside:.3f} colour {colour:5.1f} "
              f"{'PASS' if not problems else 'FAIL ' + '; '.join(problems)}")
        failed |= bool(problems)
        layout[tier] = entry
        rows.append((target, rebuilt, entry))

    (OUT / "layout.json").write_text(json.dumps(layout, indent=2) + "\n")
    sheet(rows)
    effects()
    return not failed


def sheet(rows):
    cell = 220
    out = Image.new("RGBA", (cell * 3, cell * len(rows)), (46, 32, 24, 255))
    draw = ImageDraw.Draw(out)
    for i, (target, rebuilt, entry) in enumerate(rows):
        for j, img in enumerate((target, rebuilt, rebuilt)):
            im = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8)).resize((cell, cell), Image.LANCZOS)
            out.alpha_composite(im, (j * cell, i * cell))
        x0, y0 = 2 * cell, i * cell
        for key_ in ("Wing", "Gem", "Crown"):
            if key_ in entry:
                e = entry[key_]
                points = [(e["X"], e["Y"])] + ([(1 - e["X"], e["Y"])] if key_ == "Wing" else [])
                colour = {"Wing": (0, 255, 255, 255), "Gem": (255, 0, 255, 255), "Crown": (255, 255, 0, 255)}[key_]
                for px, py in points:
                    x, y = x0 + px * cell, y0 + py * cell
                    draw.ellipse((x - 4, y - 4, x + 4, y + 4), outline=colour, width=2)
                if key_ == "Gem":
                    r = e["Size"] / 2 * cell
                    x, y = x0 + e["X"] * cell, y0 + e["Y"] * cell
                    draw.ellipse((x - r, y - r, x + r, y + r), outline=colour, width=1)
    out.save(PREVIEW / "layers.png")


def effects():
    """The emblems' light, white so the game tints it: fx_glow (a soft round glow, the gem's at a promotion),
    fx_rays (a sunburst of tapering rays behind Sunborn and Master) and fx_ring (the thin ring a promotion sends
    out). Drawn at four times the size and scaled down."""
    ss = 4

    def grid(size):
        ys, xs = np.mgrid[0 : size * ss, 0 : size * ss].astype(np.float32)
        return (xs + 0.5) / ss / size * 2 - 1, (ys + 0.5) / ss / size * 2 - 1

    def write(alpha, size, name):
        a = np.clip(alpha, 0, 1)
        img = Image.fromarray((np.dstack([np.ones_like(a)] * 3 + [a]) * 255).astype(np.uint8))
        img.resize((size, size), Image.LANCZOS).save(OUT / f"fx_{name}.png")

    x, y = grid(256)
    r = np.hypot(x, y)
    write(np.exp(-(r / 0.42) ** 2) * (r < 1), 256, "glow")

    x, y = grid(512)
    r, angle = np.hypot(x, y), np.arctan2(y, x)
    count = 16
    # Each ray is widest at the middle and runs out to a point; every other one is shorter.
    phase = np.abs(((angle / (2 * np.pi) * count) % 1) - 0.5) * 2
    long = (np.floor(angle / (2 * np.pi) * count) % 2 == 0)
    reach = np.where(long, 0.98, 0.74)
    width = np.where(long, 0.95, 0.8) * np.clip(1 - r / reach, 0, 1) ** 0.8
    ray = np.clip((width - (1 - phase)) / 0.12 + 0.5, 0, 1)
    fade = np.clip((r - 0.1) / 0.25, 0, 1) * np.clip((reach - r) / 0.35, 0, 1)
    write(ray * fade * 0.85 + np.exp(-(r / 0.4) ** 2) * 0.3, 512, "rays")

    x, y = grid(512)
    r = np.hypot(x, y)
    write(np.exp(-((r - 0.86) / 0.035) ** 2) + 0.35 * np.exp(-((r - 0.8) / 0.12) ** 2) * (r < 0.86), 512, "ring")


def check_config() -> bool:
    layout = json.loads((OUT / "layout.json").read_text())
    text = CONFIG.read_text()
    ok = True
    for tier, entry in layout.items():
        block = re.search(r'Name = "' + tier.capitalize() + r'".*?Crest = (\{.*?\n\t\t\}),', text, re.S)
        if not block:
            print(f"{tier}: no Crest in Config")
            ok = False
            continue
        for part, values in entry.items():
            found = re.search(part + r" = \{ X = ([\d.]+), Y = ([\d.]+), Size = ([\d.]+) \}", block.group(1))
            if not found or any(abs(float(v) - values[k]) > 5e-5 for v, k in zip(found.groups(), ("X", "Y", "Size"))):
                print(f"{tier}: {part} differs from layout.json {values}")
                ok = False
        images = ["Body", "Shine"] + (["Wing", "WingLeft"] if "Wing" in entry else []) + (
            ["Crown"] if "Crown" in entry else [])
        for name in images:
            if not re.search(r"\b" + name + r' = "rbxassetid://\d+"', block.group(1)):
                print(f"{tier}: no {name} image")
                ok = False
    print("Config matches layout.json" if ok else "Config differs")
    return ok


if __name__ == "__main__":
    if "--check" in sys.argv:
        sys.exit(0 if check_config() else 1)
    sys.exit(0 if build() else 1)
