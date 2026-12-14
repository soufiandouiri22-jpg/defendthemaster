"""Draws the stone face for the throne rooms' backwall: Art/Models/Colosseum/backwall_face.png.

The backwall's Meshy texture (backwall_base_color.png) gives the big flat face behind the Master only a few pixels
per stud, Roblox halving it to 1024 at import too, so its stones go soft up close (owner, 2026-12-10). This is a
seamless tile of the same sandstone blocks, painted in the same way (soft colour from block to block, fine strokes,
dark grooves lit along their lower edge), that ColosseumBuilder lays over that face and the pillars' by it, repeating
it every TILE_U by TILE_V studs: blocks as big as the mesh's own (rows about 2.4 studs high, each block about twice as
long). It is painted at PX pixels a stud and saved at SHOWN, about the mesh's own on its pillars, so it is no sharper
than the arena round it (owner, 2026-12-10: painted sharp, it stood out).

Upload it through Studio (the Studio MCP's upload_image, from a local http.server on Art/Models/Colosseum) and put
its id in src/shared/Assets.luau as BackwallFace.

    python3 Tools/backwall_texture.py
"""

import random
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

OUT = Path(__file__).resolve().parent.parent / "Art" / "Models" / "Colosseum" / "backwall_face.png"

# The tile's size in studs (ColosseumBuilder's StudsPerTileU/V) and its rows of blocks: ROWS rows of BLOCKS blocks.
TILE_U, TILE_V = 15.6, 14.52
ROWS, BLOCKS = 6, 3
W = 1024
H = round(W * TILE_V / TILE_U)
PX = W / TILE_U  # pixels per stud
SHOWN = 10  # pixels per stud saved

STONE = np.array([216, 200, 168], dtype=np.float32)
GROOVE = np.array([118, 98, 74], dtype=np.float32)
GROOVE_WIDTH = 0.16 * PX
LIP = 0.09 * PX  # the lit lower edge of a groove
BEVEL = 0.22 * PX  # the block's rounded rim


def periodic_noise(rng, sigma_x, sigma_y):
    """Smooth noise in -1..1 that wraps round the tile both ways."""
    field = gaussian_filter(rng.standard_normal((H, W)), (sigma_y, sigma_x), mode="wrap")
    return field / (np.abs(field).max() + 1e-6)


def layout(rng):
    """Every row's blocks as (start, length) in pixels; a row's joints stay clear of those of the rows by it."""
    rows = []
    for r in range(ROWS):
        for _ in range(200):
            lengths = np.array([rng.uniform(0.78, 1.22) for _ in range(BLOCKS)])
            lengths = lengths / lengths.sum() * W
            start = rng.uniform(0, W)
            joints = [(start + lengths[:k].sum()) % W for k in range(BLOCKS)]
            near = rows[-1]["joints"] if rows else []
            first = rows[0]["joints"] if r == ROWS - 1 else []

            def clear(others):
                return all(min(abs(j - o), W - abs(j - o)) > 0.25 * W / BLOCKS for j in joints for o in others)

            if clear(near) and clear(first):
                break
        rows.append({"joints": joints, "starts": [(j, lengths[k]) for k, j in enumerate(joints)]})
    return rows


def shrink(colour):
    """`colour` down to SHOWN pixels a stud, still seamless: resized with a band of its other side round it."""
    w, h = round(TILE_U * SHOWN), round(TILE_V * SHOWN)
    pad = W // 8
    wrapped = np.pad(colour, ((pad, pad), (pad, pad), (0, 0)), mode="wrap")
    sx, sy = w / W, h / H
    big = Image.fromarray(np.clip(wrapped, 0, 255).astype(np.uint8))
    small = big.resize((round(wrapped.shape[1] * sx), round(wrapped.shape[0] * sy)), Image.LANCZOS)
    left, top = round(pad * sx), round(pad * sy)
    return small.crop((left, top, left + w, top + h))


def main():
    rng = np.random.default_rng(12)
    pick = random.Random(12)
    rows = layout(pick)
    ys, xs = np.mgrid[0:H, 0:W].astype(np.float32)
    row_h = H / ROWS

    colour = np.zeros((H, W, 3), dtype=np.float32)
    # Per pixel: distance to its block's edge above/below and left/right, and the block's own tone.
    edge_top = np.zeros((H, W), dtype=np.float32)
    edge_bottom = np.zeros((H, W), dtype=np.float32)
    edge_side = np.zeros((H, W), dtype=np.float32)
    tone = np.zeros((H, W), dtype=np.float32)
    warmth = np.zeros((H, W), dtype=np.float32)
    for r, row in enumerate(rows):
        y0 = r * row_h
        band = (ys >= y0) & (ys < y0 + row_h)
        edge_top[band] = (ys - y0)[band]
        edge_bottom[band] = (y0 + row_h - ys)[band]
        for start, length in row["starts"]:
            u = (xs - start) % W
            inside = band & (u < length)
            edge_side[inside] = np.minimum(u, length - u)[inside]
            tone[inside] = pick.uniform(-0.07, 0.06)
            warmth[inside] = pick.uniform(-1, 1)

    # Hand-cut edges: every edge wanders a little in and out.
    wobble = periodic_noise(rng, 14, 14) * 0.07 * PX
    edge_top = edge_top + wobble
    edge_bottom = edge_bottom - wobble
    edge_side = edge_side + periodic_noise(rng, 14, 14) * 0.07 * PX

    # The stone: its block's tone, between a warm and a greyer sandstone, broad soft patches, mottling, fine
    # horizontal strokes as of a brush and small pits.
    patches = periodic_noise(rng, 60, 40)
    mottle = periodic_noise(rng, 7, 7)
    strokes = periodic_noise(rng, 14, 1.2)
    grain = periodic_noise(rng, 1.2, 1.2)
    pits = np.clip(periodic_noise(rng, 1.6, 1.6) - 0.55, 0, 1) / 0.45
    shade = 1 + tone + 0.06 * patches + 0.04 * mottle + 0.035 * strokes + 0.03 * grain - 0.18 * pits
    grey = np.array([196, 190, 178], dtype=np.float32)
    mix = (np.clip(warmth, -1, 1) * 0.2 + 0.7)[..., None]
    colour[:] = STONE * mix + grey * (1 - mix)
    colour *= shade[..., None]

    # The block's body: lit along its top rim, in shade towards and along its bottom, a little at its ends.
    rim_top = np.clip(1 - (edge_top - GROOVE_WIDTH / 2) / BEVEL, 0, 1)
    rim_bottom = np.clip(1 - (edge_bottom - GROOVE_WIDTH / 2) / BEVEL, 0, 1)
    rim_side = np.clip(1 - (edge_side - GROOVE_WIDTH / 2) / BEVEL, 0, 1)
    down = np.clip(edge_top / row_h, 0, 1)
    colour *= (1 + 0.08 * rim_top - 0.12 * rim_bottom - 0.06 * rim_side - 0.06 * down)[..., None]

    # The grooves between the blocks: deep in shade under the block above, lit along their lower lip.
    edge = np.minimum(np.minimum(edge_top, edge_bottom), edge_side)
    groove = edge < GROOVE_WIDTH / 2
    depth = np.clip(edge / (GROOVE_WIDTH / 2), 0, 1)
    groove_colour = GROOVE * (0.85 + 0.25 * depth + 0.08 * patches)[..., None]
    lip = (edge_top >= GROOVE_WIDTH / 2) & (edge_top < GROOVE_WIDTH / 2 + LIP)
    colour = np.where(groove[..., None], groove_colour, colour)
    colour = np.where(lip[..., None], colour * 1.08, colour)

    # Soften it a touch, as painted, wrapping round the tile.
    colour = gaussian_filter(colour, (0.7, 0.7, 0), mode="wrap")
    image = shrink(colour)
    image.save(OUT)
    print(f"{OUT.name}: {image.width}x{image.height}, {image.width / TILE_U:.1f} px per stud")


if __name__ == "__main__":
    main()
