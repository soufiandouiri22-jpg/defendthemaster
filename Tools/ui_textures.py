"""Draws the ability indicators (design 06) and the crosshairs (design 09) as PNGs in Art/UI/.

The indicators are white with soft alpha gradients and a fine outline, so the game tints them (gold, white, red) with
ImageColor3; the crosshairs carry their colours. Every shape is drawn from a distance field at four times the size and
scaled down, so the edges stay smooth. Upload the PNGs through Studio (the Studio MCP's upload_image, from a local
http.server on Art/UI) and put their ids in src/shared/Assets.luau.

    python3 Tools/ui_textures.py
"""

from pathlib import Path

import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parent.parent / "Art" / "UI"
SS = 4


def grid(w, h):
    """Pixel centres in units where the image is w x h (y down)."""
    ys, xs = np.mgrid[0 : h * SS, 0 : w * SS].astype(np.float32)
    return (xs + 0.5) / SS, (ys + 0.5) / SS


def coverage(d, soft=0.75):
    """Anti-aliased inside (distance d < 0 inside), in output pixels."""
    return np.clip(0.5 - d / soft, 0, 1)


def band(d, width):
    """A line of `width` pixels along d = 0."""
    return coverage(np.abs(d) - width / 2)


def save(rgba, name):
    h, w = rgba.shape[:2]
    img = Image.fromarray((np.clip(rgba, 0, 1) * 255).astype(np.uint8), "RGBA")
    img = img.resize((w // SS, h // SS), Image.LANCZOS)
    OUT.mkdir(parents=True, exist_ok=True)
    img.save(OUT / name)
    print("wrote", OUT / name, img.size)


def white(alpha):
    rgba = np.ones(alpha.shape + (4,), np.float32)
    rgba[..., 3] = alpha
    return rgba


def disc():
    """A disc: a faint centre growing to the rim, a fine bright outline and a soft glow just inside it."""
    n = 512
    x, y = grid(n, n)
    r = np.hypot(x - n / 2, y - n / 2)
    edge = n / 2 - 6
    d = r - edge
    inside = coverage(d)
    t = np.clip(r / edge, 0, 1)
    fill = (0.22 + 0.25 * t**2.2) * inside
    glow = np.exp(-np.maximum(-d, 0) / 16) * 0.45 * inside
    line = band(d, 5) * 1.0
    save(white(np.maximum(fill + glow, line)), "indicator_disc.png")


def ring():
    """The enemy warning: a soft ring with a bright core line."""
    n = 512
    x, y = grid(n, n)
    r = np.hypot(x - n / 2, y - n / 2)
    d = r - (n / 2 - 40)
    soft = np.exp(-(d / 14) ** 2) * 0.55
    line = band(d, 4) * 0.95
    save(white(np.maximum(soft, line)), "indicator_ring.png")


def cone(angle=70):
    """A cone from its apex at the bottom centre, `angle` degrees wide, as tall as its reach: a fill that grows with the
    distance, fine outlines along both sides and the arc, and three faint arcs inside."""
    half = np.radians(angle / 2)
    h = 512
    w = int(np.ceil(2 * np.sin(half) * h)) + 16
    x, y = grid(w, h)
    px, py = x - w / 2, (h - 4) - y
    r = np.hypot(px, py)
    a = np.arctan2(px, py)
    reach = h - 10
    d_arc = r - reach
    side = np.abs(a) - half
    d_side = np.sin(np.minimum(np.abs(side), np.pi / 2)) * r * np.sign(side)
    d = np.maximum(d_arc, d_side)
    inside = coverage(d)
    t = np.clip(r / reach, 0, 1)
    fill = (0.20 + 0.25 * t**1.6) * inside
    glow = np.exp(-np.maximum(-d, 0) / 14) * 0.45 * inside
    line = band(d, 5) * 1.0
    arcs = sum(band(r - reach * k, 2.5) for k in (0.25, 0.5, 0.75)) * 0.4 * inside
    save(white(np.maximum(fill + glow + arcs, line)), "indicator_cone.png")


# The skillshot arrow in two pieces, so its shaft stretches to any length and its head keeps its shape: the shaft is
# SHAFT of the image's width, the head the whole width.
ARROW_W = 256
SHAFT = 0.5


def arrow_shaft():
    """The shaft, pointing up: brightening from its tail to the head, with fine outlines along its sides."""
    w, h = ARROW_W, 512
    x, y = grid(w, h)
    half = w * SHAFT / 2
    d_side = np.abs(x - w / 2) - half
    inside = coverage(d_side)
    t = 1 - y / h
    fill = (0.06 + 0.34 * t**1.3) * inside
    glow = np.exp(-np.maximum(-d_side, 0) / 9) * (0.15 + 0.25 * t) * inside
    core = np.exp(-((x - w / 2) / 14) ** 2) * 0.22 * t * inside
    line = band(d_side, 3.5) * (0.35 + 0.6 * t)
    save(white(np.maximum(fill + glow + core, line)), "indicator_arrow_shaft.png")


def arrow_head():
    """The head, pointing up, its base as wide as the image; the base's outline leaves the shaft's width open."""
    w, h = ARROW_W, 224
    x, y = grid(w, h)
    top, base = 8, h - 2
    k = (w / 2 - 8) / (base - top)
    d_side = (np.abs(x - w / 2) - k * (y - top)) / np.sqrt(1 + k * k)
    d = np.maximum(d_side, y - (base - 4))
    inside = coverage(d)
    fill = 0.42 * inside
    glow = np.exp(-np.maximum(-d, 0) / 10) * 0.4 * inside
    line = band(d, 3.5) * 0.95
    line = np.where((np.abs(x - w / 2) < w * SHAFT / 2 - 2) & (y > base - 12), 0, line)
    save(white(np.maximum(fill + glow, line)), "indicator_arrow_head.png")


def crosshair(name, colour, outline, enemy=False):
    """Four triangles pointing at the centre and a dot (design 09); the enemy one has a thin ring and a hollow centre."""
    n = 128
    x, y = grid(n, n)
    px, py = x - n / 2, y - n / 2
    alpha = np.zeros_like(px)
    shade = np.zeros_like(px)
    for rot in range(4):
        ang = rot * np.pi / 2 + (np.pi / 4 if enemy else 0)
        c, s = np.cos(ang), np.sin(ang)
        u = c * px + s * py
        v = -s * px + c * py
        tip, base, half = 20, 46, 13
        k = half / (base - tip)
        d_side = (np.abs(v) - k * (u - tip)) / np.sqrt(1 + k * k)
        d = np.maximum(d_side, np.maximum(tip - u, u - base))
        a = coverage(d)
        lit = np.clip(0.55 + 0.45 * (1 - (u - tip) / (base - tip)), 0, 1)
        shade = np.where(a > alpha, lit, shade)
        alpha = np.maximum(alpha, a)
        outline_a = coverage(d - 3) * (1 - a)
        alpha = np.maximum(alpha, outline_a * 0.9)
        shade = np.where(outline_a > 0.5, -1, shade)
    r = np.hypot(px, py)
    if enemy:
        hollow = coverage(np.abs(r - 7) - 3)
        ring_line = band(r - 40, 2) * 0.8
        dot = np.maximum(hollow, ring_line)
    else:
        dot = coverage(r - 5)
    shade = np.where(dot > alpha, 1, shade)
    alpha = np.maximum(alpha, dot)
    rgba = np.zeros(px.shape + (4,), np.float32)
    col, dark = np.array(colour, np.float32) / 255, np.array(outline, np.float32) / 255
    for i in range(3):
        rgba[..., i] = np.where(shade < 0, dark[i], col[i] * (0.75 + 0.25 * np.clip(shade, 0, 1)))
    rgba[..., 3] = alpha
    save(rgba, name)


def crown_sdf(x, y, w, h):
    """A crown filling a w x h box: a band with three points, each tipped with a ball (distance, negative inside)."""
    band_top, band_bottom = h * 0.62, h * 0.9
    left, right = w * 0.12, w * 0.88
    d_band = np.maximum(np.maximum(left - x, x - right), np.maximum(band_top - y, y - band_bottom))
    d = d_band
    tips = [(w * 0.18, h * 0.24), (w * 0.5, h * 0.1), (w * 0.82, h * 0.24)]
    for tx, ty in tips:
        # A point from the band up to its tip, as wide at the band as a third of it.
        half = w * 0.19
        base_y = band_top + 2
        k = half / (base_y - ty)
        d_side = (np.abs(x - tx) - k * (y - ty)) / np.sqrt(1 + k * k)
        d_point = np.maximum(np.maximum(d_side, np.maximum(ty - y, y - base_y)), np.maximum(left - x, x - right))
        d = np.minimum(d, d_point)
        d = np.minimum(d, np.hypot(x - tx, y - ty) - w * 0.075)
    return d, band_top, band_bottom


def crown():
    """The Master's crown over his team's health bar (design 05): white and grey shading under a dark outline, so the
    game tints it in the team's colour; a lighter band with three jewels."""
    w, h = 160, 136
    x, y = grid(w, h)
    d, band_top, band_bottom = crown_sdf(x, y, w, h)
    outline = 7
    inside = coverage(d)
    alpha = coverage(d - outline)
    light = np.clip(1.0 - 0.45 * (y / h), 0, 1)
    shade = np.where(inside > 0, light, 0.18)
    band = (y > band_top + 4) & (y < band_bottom - 4) & (inside > 0.5)
    shade = np.where(band, np.clip(light + 0.12, 0, 1), shade)
    for jx in (0.3, 0.5, 0.7):
        jewel = coverage(np.hypot(x - w * jx, y - (band_top + band_bottom) / 2) - h * 0.06)
        shade = np.where(jewel > 0.5, 0.55, shade)
    rgba = np.zeros(x.shape + (4,), np.float32)
    for i in range(3):
        rgba[..., i] = shade
    rgba[..., 3] = alpha
    save(rgba, "hud_crown.png")


def smin(a, b, k):
    """A union of two distance fields with a rounded fillet of about k where they meet."""
    h = np.clip(k - np.abs(a - b), 0, None) / k
    return np.minimum(a, b) - h * h * k / 4


def rounded_box(x, y, cx, cy, hx, hy, r):
    qx, qy = np.abs(x - cx) - (hx - r), np.abs(y - cy) - (hy - r)
    return np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r


def paint(rgba, mask, colour):
    """Lays `colour` (one colour, or one per pixel) over rgba where mask is 1."""
    for i in range(3):
        c = colour[..., i] if np.ndim(colour) > 1 else colour[i]
        rgba[..., i] = rgba[..., i] * (1 - mask) + c * mask


def rgb(*c):
    return np.array(c, np.float32) / 255


def polygon_sdf(x, y, points):
    """Distance to a closed polygon (negative inside)."""
    d = np.full(x.shape, np.inf, np.float32)
    inside = np.zeros(x.shape, bool)
    n = len(points)
    for i in range(n):
        (ax, ay), (bx, by) = points[i], points[(i + 1) % n]
        ex, ey = bx - ax, by - ay
        px, py = x - ax, y - ay
        t = np.clip((px * ex + py * ey) / (ex * ex + ey * ey), 0, 1)
        d = np.minimum(d, np.hypot(px - ex * t, py - ey * t))
        crosses = (ay > y) != (by > y)
        inside ^= crosses & (x < ax + (y - ay) * ex / np.where(by == ay, 1, by - ay))
    return np.where(inside, -d, d)


def team_crown(name, body, deep, light, line):
    """The top bar's crown (design 05) in its team's colours: one flat body with a zigzag top of three points, balls
    on their tips, a band under it behind a dark line, a dark outline, and light catching the upper left edges."""
    w, h = 160, 150
    x, y = grid(w, h)
    side_tip, mid_tip, valley, split, foot = 38, 22, 66, 104, 138
    left, right = 22, w - 22
    top = [(left, split), (left, side_tip), (w * 0.35, valley), (w / 2, mid_tip), (w * 0.65, valley), (right, side_tip),
           (right, split)]

    def shape(dx, dy):
        upper = polygon_sdf(x - dx, y - dy, top)
        lower = rounded_box(x - dx, y - dy, w / 2, (split + foot) / 2, (right - left) / 2 + 3, (foot - split) / 2, 5)
        balls = [np.hypot(x - dx - tx, y - dy - ty) - 11 for tx, ty in ((left, side_tip), (w / 2, mid_tip),
                                                                         (right, side_tip))]
        return np.minimum.reduce([upper - 2, lower] + balls)

    d = shape(0, 0)
    outline = 6
    rgba = np.zeros(x.shape + (4,), np.float32)
    t = np.clip((y - mid_tip) / (foot - mid_tip), 0, 1)[..., None]
    paint(rgba, np.ones_like(x), body * (1 - t) + deep * t)
    paint(rgba, coverage(d) * coverage(-shape(6, 6)), light)
    paint(rgba, band(y - split, 5) * coverage(d), line)
    for tx, ty in ((left, side_tip), (w / 2, mid_tip), (right, side_tip)):
        ball = np.hypot(x - tx, y - ty) - 11
        paint(rgba, coverage(ball), light)
        paint(rgba, band(ball, 3.5) * (y > ty + 2), line)
        paint(rgba, coverage(np.hypot(x - tx + 3.5, y - ty + 3.5) - 3.5), rgb(255, 255, 255))
    paint(rgba, coverage(-d) * coverage(d - outline), line)
    rgba[..., 3] = coverage(d - outline)
    save(rgba, name)


# The score board of design 05, in the HUD's 1080-line units: a cream board with a dark tab hanging under its middle
# for the clock. Drawn at 1.5 times its size on screen.
BOARD_W, BOARD_H, TAB_H = 672, 88, 48
BOARD_K = 1.5


def scoreboard():
    pad = 4
    w, h = round((BOARD_W + 2 * pad) * BOARD_K), round((BOARD_H + TAB_H + 2 * pad) * BOARD_K)
    x, y = grid(w, h)
    x, y = x / BOARD_K - pad, y / BOARD_K - pad
    cx = BOARD_W / 2
    board = rounded_box(x, y, cx, BOARD_H / 2, BOARD_W / 2, BOARD_H / 2, 18)
    bottom = BOARD_H + TAB_H
    slant = np.clip(y - BOARD_H, 0, None) * 0.3
    tab = rounded_box(x + np.sign(x - cx) * slant, y, cx, (BOARD_H - 20 + bottom) / 2, 100, (bottom - BOARD_H + 20) / 2, 16)
    d = smin(board, tab, 16)
    outline = 3.5
    rgba = np.zeros(x.shape + (4,), np.float32)
    t = np.clip(y / BOARD_H, 0, 1)[..., None]
    paint(rgba, np.ones_like(x), rgb(255, 238, 196) * (1 - t) + rgb(246, 206, 148) * t)
    paint(rgba, band(y - 7, 2.5) * coverage(board + 6), rgb(255, 250, 232))
    paint(rgba, coverage(board + outline) * np.clip((y - (BOARD_H - 12)) / 2, 0, 1), rgb(226, 182, 122))
    split = BOARD_H - 3
    below = np.clip((y - split) * 2, 0, 1)
    tt = np.clip((y - split) / TAB_H, 0, 1)[..., None]
    paint(rgba, below, rgb(82, 52, 26) * (1 - tt) + rgb(52, 30, 12) * tt)
    paint(rgba, band(y - (split + 3), 2) * coverage(tab + 7), rgb(126, 86, 46))
    paint(rgba, coverage(-d) * coverage(d - outline), rgb(58, 30, 8))
    rgba[..., 3] = coverage(d - outline)
    save(rgba, "hud_scoreboard.png")


def coin():
    """The coin of the coin counter (design 05): gold with a darker rim, an inner ring and a raised crown."""
    n = 128
    x, y = grid(n, n)
    r = np.hypot(x - n / 2, y - n / 2)
    edge = n / 2 - 4
    alpha = coverage(r - edge)
    gold = np.array((246, 196, 64), np.float32) / 255
    deep = np.array((176, 116, 24), np.float32) / 255
    dark = np.array((94, 56, 12), np.float32) / 255
    light = np.clip(1.15 - 0.5 * ((x + y) / (2 * n)), 0, 1.2)
    rgba = np.zeros(x.shape + (4,), np.float32)
    for i in range(3):
        rgba[..., i] = gold[i] * light
    rim = coverage(-(r - (edge - 9)))
    inner = band(r - (edge - 18), 3)
    cw, ch = n * 0.5, n * 0.42
    cd, _, _ = crown_sdf(x - (n - cw) / 2, y - (n - ch) / 2 - 2, cw, ch)
    raised = coverage(cd)
    raised_edge = band(cd, 3)
    for i in range(3):
        c = rgba[..., i]
        c = np.where(rim > 0.5, deep[i] * light, c)
        c = c * (1 - inner) + dark[i] * inner
        c = c * (1 - raised) + (gold[i] * 1.12) * raised
        c = c * (1 - raised_edge) + deep[i] * raised_edge
        rgba[..., i] = c
    outline = band(r - edge, 3)
    for i in range(3):
        rgba[..., i] = rgba[..., i] * (1 - outline) + dark[i] * outline
    rgba[..., 3] = alpha
    save(rgba, "hud_coin.png")


GEM_PURPLE = {
    "top": rgb(238, 206, 255),
    "light": rgb(204, 146, 255),
    "mid": rgb(162, 88, 236),
    "dark": rgb(112, 46, 196),
    "deep": rgb(70, 20, 140),
    "line": rgb(34, 10, 62),
    "edge": rgb(250, 236, 255),
}


def gem_facets(cx, cy, s, tilt=0.0):
    """A brilliant-cut gem seen from the front, `s` wide round (cx, cy) and turned `tilt` degrees: its outline and its
    facets with their shades, lit from the upper left. The table is a third of the girdle's width up top; the culet
    points down."""
    outline, facets = gem_points(cx, cy, s)
    a = np.radians(tilt)

    def turn(p):
        dx, dy = p[0] - cx, p[1] - cy
        return (cx + dx * np.cos(a) - dy * np.sin(a), cy + dx * np.sin(a) + dy * np.cos(a))

    return [turn(p) for p in outline], [([turn(p) for p in pts], shade) for pts, shade in facets]


def gem_points(cx, cy, s):
    hgt = s * 0.92
    top, girdle, culet = cy - hgt * 0.42, cy - hgt * 0.42 + hgt * 0.3, cy + hgt * 0.58
    left, right = cx - s / 2, cx + s / 2
    t0, t1, tm = (cx - s * 0.22, top), (cx + s * 0.22, top), (cx, top)
    g0, g1, g2, g3 = (left, girdle), (cx - s * 0.2, girdle), (cx + s * 0.2, girdle), (right, girdle)
    c = (cx, culet)
    outline = [t0, t1, g3, c, g0]
    facets = [
        ([g0, t0, g1], "light"),
        ([t0, tm, g1], "top"),
        ([tm, g2, g1], "light"),
        ([tm, t1, g2], "mid"),
        ([t1, g3, g2], "dark"),
        ([g0, g1, c], "mid"),
        ([g1, g2, c], "dark"),
        ([g2, g3, c], "deep"),
    ]
    return outline, facets


def draw_gem(rgba, x, y, cx, cy, s, colours=GEM_PURPLE, outline_px=None, tilt=0.0):
    """Draws one gem over rgba and returns its coverage with the outline."""
    outline, facets = gem_facets(cx, cy, s, tilt)
    line = outline_px if outline_px is not None else max(2.5, s / 18)
    d = polygon_sdf(x, y, outline)
    body = coverage(d)
    # Each facet a little lighter at the top than at the bottom, as light falls in from above.
    fall = np.clip(1.1 - 0.25 * (y - (cy - s / 2)) / s, 0.8, 1.12)[..., None]
    for points, shade in facets:
        fd = polygon_sdf(x, y, points)
        paint(rgba, coverage(fd + 0.6) * body, np.clip(colours[shade] * fall, 0, 1))
        # A fine light edge along every facet, as cut glass catches the light.
        paint(rgba, band(fd, max(1.0, s / 90)) * body * 0.5, colours["edge"])
    # The table's gleam: a soft white stroke across its left facet.
    top_facet = facets[1][0]
    gx, gy = np.mean([p[0] for p in top_facet]), np.mean([p[1] for p in top_facet])
    gleam = np.hypot((x - gx) / (s * 0.07), (y - gy) / (s * 0.035)) - 1
    paint(rgba, coverage(gleam * s * 0.035) * 0.8 * body, rgb(255, 255, 255))
    ring = coverage(-d) * coverage(d - line)
    paint(rgba, ring, colours["line"])
    alpha = coverage(d - line)
    rgba[..., 3] = np.maximum(rgba[..., 3], alpha)
    return alpha


def sparkle(rgba, x, y, cx, cy, r, strength=1.0):
    """A four-pointed white twinkle of radius r at (cx, cy), with a soft glow."""
    px, py = np.abs(x - cx), np.abs(y - cy)
    star = np.minimum(px * 4 + py, py * 4 + px) - r
    glow = np.exp(-(np.hypot(px, py) / (r * 0.45)) ** 2) * 0.6
    a = np.clip(coverage(star) + glow, 0, 1) * strength
    paint(rgba, a, rgb(255, 255, 255))
    rgba[..., 3] = np.maximum(rgba[..., 3], a)


def gem():
    """The gem of the gem counter and every gem price, drawn as the coin is: a faceted purple gem under a dark outline,
    lit from the upper left, with a twinkle on its table. Its outline, culet's point included, whole in the image and
    level with a number beside it, whose figures sit a little low in their line: `low` of the image below its middle
    (owner, 2026-11-30: its point was cut off, and it stood too low, then too high, measured on the screen)."""
    n = 128
    s = n - 24
    hgt = s * 0.92
    # The outline reaches `line` above the table and about 1.5 `line` below the point.
    line = 4
    low = 0.03
    cy = n / 2 - 0.08 * hgt - 0.25 * line + low * n
    x, y = grid(n, n)
    rgba = np.zeros(x.shape + (4,), np.float32)
    draw_gem(rgba, x, y, n / 2, cy, s, outline_px=line)
    sparkle(rgba, x, y, n * 0.3, cy - hgt * 0.42 + 7, 13)
    save(rgba, "hud_gem.png")


# The gem packs of the shop (Lobby.ShopPage, Config.Gems.Packs), smallest first: gems heaped higher in each, as
# (x, y, size) in a 256 square, the back ones first.
# (x, y, size, tilt in degrees), so a heap lies loose rather than stacked.
GEM_PILES = [
    [(128, 124, 150, 0)],
    [(80, 166, 96, -16), (178, 168, 92, 14), (128, 108, 122, 0)],
    [(58, 186, 78, -20), (198, 188, 76, 18), (126, 192, 86, 4), (86, 136, 92, -10), (170, 134, 90, 12),
     (128, 84, 106, 0)],
    [(38, 204, 64, -24), (220, 206, 62, 22), (92, 210, 72, 8), (160, 212, 70, -10), (62, 160, 76, -14),
     (196, 158, 74, 16), (128, 166, 84, 2), (92, 114, 84, -8), (166, 112, 82, 10), (128, 64, 98, 0)],
]


# A Robux product's icon is drawn in a 256 square and saved at 512, as Roblox asks, and Roblox shows it cut to the
# circle inside its square (the game page's store, owner 2026-12-15: the tile's corners and the outer gems were cut).
# What lies on its ground is scaled about the middle so its farthest point stays about 104 from it, inside the ring.
PRODUCT_SIZE = 512
GEM_PACK_SCALE = [1.05, 0.94, 0.83, 0.73]
PASS_SCALE = {"premium": 1.0, "level": 0.9, "levels": 0.88, "bundle": 0.95}


def product_grids(scale):
    """The grid of a Robux product's icon in units of a 256 square, and the same grid for what lies on its ground,
    for a 256 drawing scaled by `scale` about the middle."""
    x, y = grid(PRODUCT_SIZE, PRODUCT_SIZE)
    x, y = x * 256 / PRODUCT_SIZE, y * 256 / PRODUCT_SIZE
    return (x, y), (128 + (x - 128) / scale, 128 + (y - 128) / scale)


def product_ground(rgba, x, y):
    """A Robux product's dark purple ground, out to every edge, with a gold ring just inside Roblox's circle."""
    n = 256
    t = np.clip(np.hypot(x - n / 2, y - n * 0.45) / (n * 0.62), 0, 1)[..., None]
    paint(rgba, np.ones_like(x), rgb(92, 40, 160) * (1 - t) + rgb(28, 10, 52) * t)
    ring = np.hypot(x - n / 2, y - n / 2) - (n / 2 - 9)
    paint(rgba, band(ring, 3) * 0.75, rgb(255, 206, 90))
    rgba[..., 3] = 1


def gem_pack(index, background):
    """Pack `index`'s heap of gems over a purple glow; with `background`, on a Robux product's ground for its
    product's icon, else on nothing for the shop's cards."""
    n = 256
    if background:
        (gx, gy), (x, y) = product_grids(GEM_PACK_SCALE[index])
        rgba = np.zeros(x.shape + (4,), np.float32)
        product_ground(rgba, gx, gy)
    else:
        x, y = grid(n, n)
        rgba = np.zeros(x.shape + (4,), np.float32)
    # Round, and gone well inside the square's edges, so no edge of the picture shows on a card.
    r = np.hypot(x - n / 2, y - n / 2)
    window = np.clip(1 - r / (n * 0.46), 0, 1) ** 1.5
    glow = np.exp(-(r / (n * (0.2 + 0.03 * index))) ** 2) * 0.55 * window
    if background:
        paint(rgba, glow, rgb(214, 150, 255))
    else:
        # On nothing the glow is its colour at its own alpha, so its fringe does not darken.
        paint(rgba, np.ones_like(x), rgb(214, 150, 255))
        rgba[..., 3] = glow
    for gx, gy, gs, tilt in GEM_PILES[index]:
        draw_gem(rgba, x, y, gx, gy, gs, tilt=tilt)
    for k, (sx, sy, sr) in enumerate([(70, 70, 16), (196, 96, 12), (150, 40, 10), (214, 170, 9)][: index + 2]):
        sparkle(rgba, x, y, sx, sy, sr, 0.9 if k == 0 else 0.7)
    save(rgba, f"gem_pack_{index + 1}{'_icon' if background else ''}.png")


def polyline_sdf(x, y, points, radius):
    """Distance to a thick line through `points` with round ends (negative inside)."""
    dist = np.full(x.shape, np.inf, np.float32)
    for (ax, ay), (bx, by) in zip(points, points[1:]):
        ex, ey = bx - ax, by - ay
        px, py = x - ax, y - ay
        s = np.clip((px * ex + py * ey) / (ex * ex + ey * ey), 0, 1)
        dist = np.minimum(dist, np.hypot(px - ex * s, py - ey * s))
    return dist - radius


def pass_product(kind):
    """A Robux product of the season pass on the gem packs' ground: the premium track's gold crown, green
    chevrons pointing up for bought levels (one for a level, three for ten), or the crown over two chevrons for the
    premium track with ten levels."""
    n = 256
    (gx, gy), (x, y) = product_grids(PASS_SCALE[kind])
    rgba = np.zeros(x.shape + (4,), np.float32)
    product_ground(rgba, gx, gy)
    r = np.hypot(x - n / 2, y - n / 2)
    paint(rgba, np.exp(-(r / (n * 0.26)) ** 2) * 0.5, rgb(214, 150, 255))

    def draw_crown(cx, cy, w, h):
        d, band_top, band_bottom = crown_sdf(x - (cx - w / 2), y - (cy - h / 2), w, h)
        light = np.clip(1.15 - (y - (cy - h / 2)) / h * 0.6, 0, 1.2)[..., None]
        paint(rgba, coverage(d - 7), rgb(58, 30, 8))
        paint(rgba, coverage(d), rgb(255, 206, 74) * light)
        top = cy - h / 2
        for jx, colour in ((0.3, rgb(120, 200, 255)), (0.5, rgb(236, 60, 70)), (0.7, rgb(120, 200, 255))):
            jewel = np.hypot(x - (cx - w / 2 + w * jx), y - (top + (band_top + band_bottom) / 2)) - h * 0.065
            paint(rgba, coverage(jewel + 0.5), colour)
            paint(rgba, band(jewel, 2), rgb(58, 30, 8))

    def chevron(cx, cy, w, h, thick):
        points = [(cx - w / 2, cy + h / 2), (cx, cy - h / 2), (cx + w / 2, cy + h / 2)]
        d = polyline_sdf(x, y, points, thick / 2)
        light = np.clip(1.2 - (y - (cy - h / 2)) / (h + thick) * 0.6, 0, 1.2)[..., None]
        paint(rgba, coverage(d - 6), rgb(20, 52, 14))
        paint(rgba, coverage(d), rgb(130, 226, 84) * light)

    if kind == "premium":
        draw_crown(n / 2, n / 2 + 4, 170, 146)
        sparkles = [(58, 62, 16), (200, 74, 12), (206, 196, 10)]
    elif kind == "level":
        chevron(n / 2, n / 2 + 6, 150, 82, 34)
        sparkles = [(60, 70, 14), (198, 196, 10)]
    elif kind == "levels":
        for cy in (82, 130, 178):
            chevron(n / 2, cy, 150, 56, 28)
        sparkles = [(48, 60, 14), (210, 70, 12), (206, 210, 10)]
    else:
        draw_crown(n / 2, 92, 136, 116)
        for cy in (170, 208):
            chevron(n / 2, cy, 120, 36, 22)
        sparkles = [(46, 52, 14), (212, 60, 12), (40, 200, 10)]
    for k, (sx, sy, sr) in enumerate(sparkles):
        sparkle(rgba, x, y, sx, sy, sr, 0.9 if k == 0 else 0.7)
    rgba[..., 3] = 1
    save(rgba, f"pass_{kind}_icon.png")


def party_tick():
    """A ready party member's tick over his hero in the lobby (Lobby.Showcase): a green badge, lighter at the top, with
    a cream check under a dark outline, as the HUD's crowns are drawn."""
    n = 160
    x, y = grid(n, n)
    r = np.hypot(x - n / 2, y - n / 2)
    d = r - (n / 2 - 10)
    outline = 7
    rgba = np.zeros(x.shape + (4,), np.float32)
    t = np.clip(y / n, 0, 1)[..., None]
    paint(rgba, np.ones_like(x), rgb(120, 214, 84) * (1 - t) + rgb(46, 150, 40) * t)
    paint(rgba, band(r - (n / 2 - 20), 3) * coverage(d), rgb(160, 236, 120))
    points = [(n * 0.27, n * 0.52), (n * 0.43, n * 0.68), (n * 0.74, n * 0.36)]

    def stroke(dx, dy):
        dist = np.full(x.shape, np.inf, np.float32)
        for (ax, ay), (bx, by) in zip(points, points[1:]):
            ex, ey = bx - ax, by - ay
            px, py = x - dx - ax, y - dy - ay
            s = np.clip((px * ex + py * ey) / (ex * ex + ey * ey), 0, 1)
            dist = np.minimum(dist, np.hypot(px - ex * s, py - ey * s))
        return dist - 9

    check = stroke(0, 0)
    paint(rgba, coverage(check - 5) * coverage(d), rgb(28, 74, 20))
    paint(rgba, coverage(check), rgb(255, 250, 232))
    paint(rgba, coverage(-d) * coverage(d - outline), rgb(20, 52, 14))
    rgba[..., 3] = coverage(d - outline)
    save(rgba, "party_tick.png")


def edge_arrow():
    """The tips' arrow pointing at a goal (Tips.Path): a bold gold arrowhead pointing up
    with a dark outline, a lighter top half and a white gleam, as the HUD's gold."""
    n = 160
    x, y = grid(n, n)
    points = [(n / 2, 10), (n - 14, n - 30), (n / 2, n - 58), (14, n - 30)]
    d = polygon_sdf(x, y, points)
    outline = 7
    rgba = np.zeros(x.shape + (4,), np.float32)
    light = np.clip(1.15 - y / n * 0.55, 0, 1.2)
    paint(rgba, coverage(d), np.stack([255 / 255 * light, 206 / 255 * light, 74 / 255 * light], -1))
    gleam = coverage(polygon_sdf(x, y, [(n / 2, 24), (n / 2 + 16, 52), (n / 2, 46)]) + 1)
    paint(rgba, gleam * 0.8, rgb(255, 250, 220))
    paint(rgba, coverage(-d) * coverage(d - outline), rgb(58, 30, 8))
    rgba[..., 3] = coverage(d - outline)
    save(rgba, "tutorial_edge_arrow.png")


if __name__ == "__main__":
    import sys

    if sys.argv[1:] == ["gems"]:
        # The gem and the shop's gem packs, each also as its Robux product's icon.
        gem()
        for i in range(len(GEM_PILES)):
            gem_pack(i, False)
            gem_pack(i, True)
        sys.exit()
    if sys.argv[1:] == ["pass"]:
        # The season pass's Robux products' icons: its premium track, one level, ten levels and both together.
        for kind in ("premium", "level", "levels", "bundle"):
            pass_product(kind)
        sys.exit()
    if sys.argv[1:] == ["tutorial"]:
        edge_arrow()
        sys.exit()
    if sys.argv[1:] == ["party"]:
        # The party leader's crown over his hero in the lobby, gold as the coin, and a ready member's tick.
        team_crown("party_crown.png", rgb(255, 206, 70), rgb(214, 140, 28), rgb(255, 238, 160), rgb(58, 30, 8))
        party_tick()
        sys.exit()
    crown()
    team_crown("hud_crown_blue.png", rgb(30, 146, 246), rgb(12, 108, 214), rgb(140, 206, 255), rgb(10, 22, 44))
    team_crown("hud_crown_red.png", rgb(236, 52, 44), rgb(186, 26, 22), rgb(255, 150, 136), rgb(44, 10, 8))
    scoreboard()
    coin()
    disc()
    ring()
    cone()
    arrow_shaft()
    arrow_head()
    crosshair("crosshair_neutral.png", (236, 190, 84), (70, 46, 14))
    crosshair("crosshair_enemy.png", (226, 58, 46), (70, 14, 10), enemy=True)
    crosshair("crosshair_ally.png", (70, 130, 236), (14, 30, 80))
