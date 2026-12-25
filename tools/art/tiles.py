"""Ground tiles.

grass.png  - 8 grass variants (16x16 each) for the base ground layer.
water.png, soil.png, earth.png, path.png - "dual-grid" overlay sets. Each set is a
4x5 grid of 16x16 tiles: the first 16 are every combination of which of a
tile's four corners are inside the terrain (index = TL + 2*TR + 4*BL + 8*BR),
the last row holds extra variants of the completely filled tile.
The game picks the right one from the map, so edges come out rounded and
nobody has to hand-paint transitions.
"""

import math

import numpy as np

from pixel import PAL, CLEAR, canvas, value_noise, rng_grid, _hash

T = 16


def grass_tile(variant):
    """Flat base colour with small details kept away from the tile edges, so
    any variant can sit next to any other. Large-scale colour variation comes
    from a shader in the game instead, which avoids a visible 16px grid."""
    img = canvas(T, T)
    img[:, :] = PAL["g2"]
    r = np.random.default_rng(variant * 101 + 7)
    for _ in range(3):  # soft lighter clumps
        cx, cy = int(r.integers(2, T - 4)), int(r.integers(2, T - 4))
        for dx, dy in ((0, 0), (1, 0), (0, 1), (1, 1), (2, 1), (-1, 1)):
            if r.random() < 0.8 and 0 < cx + dx < T - 1:
                img[cy + dy, cx + dx] = PAL["g3"]
    for _ in range(3):  # dark specks
        x, y = int(r.integers(1, T - 1)), int(r.integers(1, T - 1))
        img[y, x] = PAL["g1"]
    # Little grass blades: a bright tip with a dark root under it, which is
    # what makes flat grass read as having height.
    r = np.random.default_rng(variant * 13 + 5)
    for _ in range(4 + variant % 3):
        x, y = int(r.integers(1, T - 2)), int(r.integers(1, T - 3))
        img[y, x] = PAL["g4"]
        img[y + 1, x] = PAL["g3"]
        if r.random() < 0.6:
            img[y + 1, x + 1] = PAL["g4"]
        img[y + 2, x] = PAL["g1"]
    if variant in (5, 7):  # a few have tiny flowers
        x, y = int(r.integers(2, T - 3)), int(r.integers(2, T - 3))
        col = PAL["wht"] if variant == 5 else PAL["v3"]
        img[y, x] = col
        img[y + 1, x] = PAL["g1"]
        x2, y2 = (x + 5) % (T - 3) + 1, (y + 7) % (T - 4) + 1
        img[y2, x2] = PAL["yel"] if variant == 5 else PAL["v4"]
        img[y2 + 1, x2] = PAL["g1"]
    return img


def grass_atlas():
    img = canvas(T * 8, T)
    for v in range(8):
        img[:, v * T:(v + 1) * T] = grass_tile(v)
    return img


# ---------------------------------------------------------------- dual grid

def corner_field(cfg, edge_noise, amp):
    """For one corner combination, returns inside[y][x] for rows -4..T-1
    (the 4 extra rows above let us draw faces that start at a top edge)."""
    tl, tr, bl, br = cfg & 1, (cfg >> 1) & 1, (cfg >> 2) & 1, (cfg >> 3) & 1
    rows = {}
    field = {}
    for y in range(-6, T):
        for x in range(T):
            u = (x + 0.5) / T
            v = max(0.0, (y + 0.5) / T)
            f = (tl * (1 - u) + tr * u) * (1 - v) + (bl * (1 - u) + br * u) * v
            f += (edge_noise[y % T, x] - 0.5) * amp
            field[(x, y)] = f
            rows[(x, y)] = f > 0.5
    return rows, field


def inside_at(rows, x, y):
    if x < 0 or x >= T or y >= T:
        # Outside the tile sideways/below: assume it continues like the edge.
        x = min(T - 1, max(0, x))
        y = min(T - 1, y)
    y = max(-6, y)
    return rows[(x, y)]


def overlay_set(paint, amp=0.35, seed=1):
    edge_noise = value_noise(T, T, 4, seed, period=T)
    img = canvas(T * 4, T * 5)
    for cfg in range(16):
        rows, field = corner_field(cfg, edge_noise, amp)
        tile = paint(rows, field, variant=0)
        ox, oy = (cfg % 4) * T, (cfg // 4) * T
        img[oy:oy + T, ox:ox + T] = tile
    full_rows, full_field = corner_field(15, edge_noise, amp)
    for v in range(4):
        img[4 * T:5 * T, v * T:(v + 1) * T] = paint(full_rows, full_field, variant=v + 1)
    return img


def water_paint(rows, field, variant):
    img = canvas(T, T)
    sparkle = rng_grid(T, T, 900 + variant)
    for y in range(T):
        for x in range(T):
            ins = rows[(x, y)]
            if not ins:
                # Land pixels next to water get a lip so the bank reads as an edge.
                below = inside_at(rows, x, y + 1)
                side = inside_at(rows, x - 1, y) or inside_at(rows, x + 1, y) \
                    or inside_at(rows, x, y - 1)
                if below:
                    img[y, x] = PAL["g4"]
                elif side:
                    img[y, x] = PAL["g1"]
                continue
            # How far up is the land? The first rows below land are the
            # earth bank seen from the front (this is the 3/4 view cue).
            k = 0
            for k in range(1, 8):
                if not inside_at(rows, x, y - k):
                    break
            else:
                k = 99
            depth = field[(x, y)] - 0.5
            if k == 1:
                c = PAL["d4"]
            elif k in (2, 3):
                c = PAL["d3"] if (x * 3 + y) % 7 else PAL["d4"]
            elif k == 4:
                c = PAL["d2"]
            elif k == 5:
                c = PAL["d1"]
            elif k == 6:
                c = PAL["w5"] if sparkle[y, x] > 0.3 else PAL["w4"]
            elif k == 7:
                c = PAL["w3"]
            else:
                edge = not (inside_at(rows, x - 1, y) and inside_at(rows, x + 1, y)
                            and inside_at(rows, x, y + 1))
                if edge:
                    c = PAL["w5"] if sparkle[y, x] > 0.4 else PAL["w4"]
                elif depth < 0.12:
                    c = PAL["w3"]
                else:
                    c = PAL["w2"]
            img[y, x] = c
    if variant in (2, 4):
        # Gentle ripple dashes on open water so big ponds don't look flat.
        r = np.random.default_rng(variant * 31)
        for _ in range(1):
            x, y = int(r.integers(2, T - 6)), int(r.integers(2, T - 2))
            ln = int(r.integers(2, 4))
            for i in range(ln):
                img[y, x + i] = PAL["w3"]
    return img


def soil_paint(rows, field, variant):
    img = canvas(T, T)
    peb = rng_grid(T, T, 400 + variant)
    for y in range(T):
        for x in range(T):
            if not rows[(x, y)]:
                if inside_at(rows, x, y + 1) or inside_at(rows, x - 1, y) \
                        or inside_at(rows, x + 1, y) or inside_at(rows, x, y - 1):
                    img[y, x] = PAL["g1"]
                continue
            k = 0
            for k in range(1, 3):
                if not inside_at(rows, x, y - k):
                    break
            else:
                k = 99
            # Furrows: each 4px row is a ridge (lit top) and a trench.
            wob = 1 if _hash(x // 3, y // 4, 9 + variant) > 0.7 else 0
            band = (y + wob) % 4
            c = [PAL["d3"], PAL["d3"], PAL["d2"], PAL["d1"]][band]
            if band == 0 and peb[y, x] > 0.55:
                c = PAL["d4"]
            if peb[y, x] > 0.95 and band < 2:
                c = PAL["d5"]
            if peb[y, x] < 0.06 and band == 2:
                c = PAL["d1"]
            if k == 1:
                c = PAL["d0"]
            elif k == 2:
                c = PAL["d1"]
            elif not inside_at(rows, x, y + 1):
                c = PAL["d2"]
            img[y, x] = c
    return img


def earth_paint(rows, field, variant):
    """Bare, dry ground: uneven patches and a few pebbles, no furrows."""
    img = canvas(T, T)
    peb = rng_grid(T, T, 700 + variant)
    patch = value_noise(T, T, 4, 61, period=T)
    for y in range(T):
        for x in range(T):
            sides = [(x, y + 1), (x - 1, y), (x + 1, y), (x, y - 1)]
            if not rows[(x, y)]:
                if any(inside_at(rows, a, b) for a, b in sides):
                    img[y, x] = PAL["g1"]
                continue
            v = patch[y, x] + (peb[y, x] - 0.5) * 0.25
            c = "d2" if v < 0.3 else "d3" if v < 0.88 else "d4"
            if peb[y, x] > 0.975:
                c = "s3"
            elif y > 0 and peb[y - 1, x] > 0.975:
                c = "d1"
            if not inside_at(rows, x, y - 1):
                c = "d1"
            elif not all(inside_at(rows, a, b) for a, b in sides):
                c = "d2"
            img[y, x] = PAL[c]
    return img


def _cobbles(seed):
    """Wrapping Voronoi stones for the path."""
    pts = []
    grid = 3
    for j in range(grid):
        for i in range(grid):
            px = (i + 0.2 + _hash(i, j, seed) * 0.6) * T / grid
            py = (j + 0.2 + _hash(i, j, seed + 1) * 0.6) * T / grid
            pts.append((px, py))
    near = np.zeros((T, T), dtype=np.int32)
    gap = np.zeros((T, T), dtype=np.float32)
    rel = np.zeros((T, T, 2), dtype=np.float32)
    for y in range(T):
        for x in range(T):
            ds = []
            for idx, (px, py) in enumerate(pts):
                for ox in (-T, 0, T):
                    for oy in (-T, 0, T):
                        dx, dy = x + 0.5 - (px + ox), y + 0.5 - (py + oy)
                        ds.append((math.hypot(dx, dy * 1.2), idx, dx, dy))
            ds.sort()
            near[y, x] = ds[0][1]
            gap[y, x] = ds[1][0] - ds[0][0]
            rel[y, x] = (ds[0][2], ds[0][3])
    return near, gap, rel


_COB = None


def path_paint(rows, field, variant):
    global _COB
    if _COB is None:
        _COB = _cobbles(77)
    near, gap, rel = _COB
    img = canvas(T, T)
    for y in range(T):
        for x in range(T):
            if not rows[(x, y)]:
                if inside_at(rows, x, y - 1) or inside_at(rows, x - 1, y) \
                        or inside_at(rows, x + 1, y):
                    img[y, x] = PAL["g1"]
                elif inside_at(rows, x, y + 1):
                    img[y, x] = PAL["g1"]
                continue
            if gap[y, x] < 1.3:
                c = PAL["s1"]
            else:
                dx, dy = rel[y, x]
                tint = _hash(int(near[y, x]), variant, 5)
                lit = -(dx + dy * 1.3)
                if lit > 2.2:
                    c = PAL["s4"]
                elif lit > -1.0:
                    c = PAL["s3"] if tint > 0.35 else PAL["s2"]
                else:
                    c = PAL["s2"]
                if gap[y, x] < 2.0 and dy > 0:
                    c = PAL["s1"]
                if variant and tint > 0.85 and lit < 0:
                    c = PAL["g2"]  # moss in a few cracks
            if not inside_at(rows, x, y + 1):
                c = PAL["s0"]  # stone thickness on the bottom edge
            img[y, x] = c
    return img


def build(out_dir):
    from pixel import save
    save(grass_atlas(), f"{out_dir}/grass.png")
    save(overlay_set(water_paint, amp=0.30, seed=3), f"{out_dir}/water.png")
    save(overlay_set(soil_paint, amp=0.18, seed=8), f"{out_dir}/soil.png")
    save(overlay_set(earth_paint, amp=0.30, seed=12), f"{out_dir}/earth.png")
    save(overlay_set(path_paint, amp=0.28, seed=5), f"{out_dir}/path.png")
