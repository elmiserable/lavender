"""Pictures for the base and the trips: the map table, the map post, empty
building plots, the buildings, piles of logs and stone, and the world map."""

import math
import os

import numpy as np

from pixel import PAL, canvas, outline, paste, save, value_noise, _hash


def rect(img, x0, y0, x1, y1, c):
    img[y0:y1, x0:x1] = PAL[c]


def map_paper(img, x0, y0, w, h):
    """A small unrolled map: land, water and a dotted route."""
    rect(img, x0, y0, x0 + w, y0 + h, "c3")
    img[y0 + h - 1, x0:x0 + w] = PAL["c1"]
    for y in range(h):
        for x in range(w):
            if (x - w * 0.72) ** 2 / 9 + (y - h * 0.5) ** 2 / 4 < 1:
                img[y0 + y, x0 + x] = PAL["w3"]
            elif (x - w * 0.25) ** 2 / 9 + (y - h * 0.4) ** 2 / 4 < 1:
                img[y0 + y, x0 + x] = PAL["l3"]
    for x in range(3, w - 3, 3):
        img[y0 + h - 3, x0 + x] = PAL["red"]


def map_table():
    img = canvas(34, 26)
    rect(img, 2, 5, 32, 17, "k4")          # top
    for x in range(2, 32, 6):
        img[5:17, x] = PAL["k3"]
    rect(img, 2, 17, 32, 20, "k2")         # front edge
    for x in (3, 28):                       # legs
        rect(img, x, 20, x + 3, 25, "k2")
        img[20:25, x] = PAL["k3"]
    map_paper(img, 6, 6, 20, 10)
    rect(img, 28, 7, 30, 11, "red")        # a small flag to mark a place
    return outline(img)


def map_post():
    img = canvas(26, 32)
    rect(img, 11, 14, 15, 31, "k2")
    img[14:31, 11] = PAL["k4"]
    rect(img, 1, 3, 25, 18, "k3")
    rect(img, 1, 3, 25, 4, "k5")
    map_paper(img, 3, 5, 20, 11)
    return outline(img)


def plot():
    """Where a building will stand: bare earth edged with stones."""
    W, H = 96, 34
    img = canvas(W, H)
    n = value_noise(W, H, 4, 77)
    for y in range(2, H - 2):
        for x in range(2, W - 2):
            v = n[y, x] + (_hash(x, y, 5) - 0.5) * 0.3
            img[y, x] = PAL["d2"] if v < 0.35 else PAL["d3"] if v < 0.72 else PAL["d4"]
    for x in range(1, W - 7, 7):
        for y in (0, H - 7):
            for yy in range(6):
                for xx in range(6):
                    if (xx in (0, 5)) and (yy in (0, 5)):
                        continue
                    img[y + yy, x + xx] = PAL["s4" if yy == 0 else "s3" if yy < 4 else "s1"]
    for y in range(6, H - 8, 6):
        for x in (1, W - 7):
            for yy in range(5):
                for xx in range(6):
                    img[y + yy, x + xx] = PAL["s4" if yy == 0 else "s3" if yy < 3 else "s1"]
    return img


def plot_sign():
    img = canvas(18, 20)
    rect(img, 8, 10, 11, 19, "k2")
    rect(img, 1, 2, 17, 12, "k4")
    rect(img, 1, 11, 17, 12, "k2")
    # A little house painted on the board.
    for i in range(4):
        img[3 + i, 8 - i:10 + i] = PAL["r3"]
    rect(img, 6, 7, 12, 10, "c3")
    img[8:10, 8:10] = PAL["k1"]
    return outline(img)


def building(W, wall_h, roof_h, walls, roof, doors=1, windows=2, floors=1, seed=1):
    """A house from the front and a little above. walls: "wood", "stone" or
    "plaster". roof: five colours, dark to light."""
    H = wall_h + roof_h + 4
    img = canvas(W, H)
    top, bot = roof_h - 2, H - 2
    for y in range(top, bot):
        for x in range(6, W - 6):
            if walls == "wood":
                c = "k1" if (y - top) % 5 == 4 else "k4" if (y - top) % 5 == 0 else "k3"
                if x in (6, 7, W - 8, W - 7):
                    c = "k2"
            elif walls == "stone":
                row = (y - top) // 5
                edge = (y - top) % 5 == 4 or (x + (row % 2) * 5) % 10 == 0
                c = "s1" if edge else ["s2", "s3", "s3", "s4"][int(_hash((x + (row % 2) * 5) // 10, row, seed) * 4)]
            else:
                c = "c1" if (x * 5 + y * 3) % 17 == 0 else "c2"
                if x in (6, 7, W - 8, W - 7) or (y - top) % (wall_h // floors) in (0, 1):
                    c = "k2"
            img[y, x] = PAL[c]
    rect(img, 6, bot - 5, W - 6, bot, "s2")          # footing
    for x in range(6, W - 6, 7):
        img[bot - 5:bot, x] = PAL["s1"]
    for y in range(top, top + 5):                      # shade under the eaves
        for x in range(6, W - 6):
            r, g, b, a = [int(v) for v in img[y, x]]
            img[y, x] = (r // 2 + 16, g // 2 + 12, b // 2 + 26, a)
    mid = W // 2
    for d in range(doors):
        dx = mid - 8 + (d * 20 - (doors - 1) * 10)
        rect(img, dx, bot - 32, dx + 16, bot, "k1")
        for x in range(dx + 1, dx + 15):
            img[bot - 31:bot, x] = PAL["k2" if x % 4 == 0 else "k3"]
        img[bot - 15, dx + 12] = PAL["yel"]
        rect(img, dx - 2, bot - 2, dx + 18, bot, "s4")
    fh = wall_h // floors
    for f in range(floors):
        wy = bot - f * fh - 28
        spots = [12, W - 26] if windows == 2 else [10, 30, W - 44, W - 24]
        if f > 0:
            spots = spots + [mid - 7]
        for wx in spots:
            rect(img, wx, wy, wx + 14, wy + 14, "k1")
            for y in range(wy + 1, wy + 13):
                for x in range(wx + 1, wx + 13):
                    d = (x - wx) - (y - wy)
                    img[y, x] = PAL["w4" if 1 <= d <= 3 else "w2"]
            img[wy + 1:wy + 13, wx + 7] = PAL["k2"]
            img[wy + 6, wx + 1:wx + 13] = PAL["k2"]
            rect(img, wx - 1, wy + 14, wx + 15, wy + 16, "k4")
    for y in range(2, roof_h + 2):                     # shingles
        t = (y - 2) / roof_h
        inset = int((1 - t) * 9)
        for x in range(1 + inset, W - 1 - inset):
            row = (y - 2) // 4
            c = 3 if t < 0.35 else 2
            if (y - 2) % 4 == 3 or (x + (0 if row % 2 else 3)) % 6 == 0:
                c = 1
            elif (y - 2) % 4 == 0 and t < 0.6:
                c = 4
            if x > W - inset - 6:
                c = min(c, 1)
            img[y, x] = PAL[roof[c]]
    cx = W - 26                                         # chimney
    rect(img, cx, 0, cx + 9, 14, "s2")
    rect(img, cx, 0, cx + 3, 14, "s3")
    rect(img, cx - 1, 0, cx + 10, 3, "s4")
    return outline(img)


def logs():
    img = canvas(24, 17)
    for cx, cy in ((5, 12), (12, 12), (19, 12), (8, 7), (15, 7)):
        for y in range(-4, 5):
            for x in range(-4, 5):
                d = math.hypot(x, y)
                if d < 4.2 and 0 <= cy + y < 17:
                    img[cy + y, cx + x] = PAL["k1" if d > 3.3 else "k5" if d > 2.2 else "k4" if d > 1.1 else "k5"]
    return outline(img)


def stones():
    img = canvas(24, 17)
    for cx, cy, r, s in ((6, 12, 5, 1), (17, 12, 5.5, 2), (12, 7, 5.5, 3)):
        for y in range(17):
            for x in range(24):
                dx, dy = x + 0.5 - cx, (y + 0.5 - cy) * 1.2
                if math.hypot(dx, dy) < r:
                    lit = -dx * 0.5 - dy * 0.8 + (_hash(x // 2, y // 2, s) - 0.5) * 3
                    img[y, x] = PAL["s5" if lit > 3 else "s4" if lit > 1 else "s3" if lit > -1.5 else "s2"]
    return outline(img)


def wood_icon():
    img = canvas(12, 10)
    rect(img, 1, 3, 11, 7, "k4")
    img[3, 1:11] = PAL["k5"]
    img[6, 1:11] = PAL["k2"]
    rect(img, 1, 3, 3, 7, "c3")
    return outline(img)


def stone_icon():
    img = canvas(12, 10)
    for y in range(2, 9):
        for x in range(1, 11):
            if ((x - 5.5) / 4.8) ** 2 + ((y - 5.2) / 3.6) ** 2 < 1:
                img[y, x] = PAL["s5" if x + y < 7 else "s4" if x + y < 11 else "s2"]
    return outline(img)


# Where the places are on the world map, in its own pixels. Keep in step
# with "pin" in scripts/base/regions.gd.
SPOTS = {"base": (88, 66), "forest": (34, 42), "lake": (128, 86), "hills": (138, 30), "practice": (42, 90)}


def world_map(W=176, H=112):
    """The whole world on one sheet of paper: woods in the west, water in the
    south-east, hills in the north-east."""
    img = canvas(W, H)
    n = value_noise(W, H, 14, 9)
    fine = value_noise(W, H, 4, 21)

    def inside(x, y):
        dx, dy = (x - W / 2) / (W / 2 - 7), (y - H / 2) / (H / 2 - 7)
        return abs(dx) ** 3 + abs(dy) ** 3 < 0.74 + n[y, x] * 0.45

    for y in range(H):
        for x in range(W):
            if inside(x, y):
                v = n[y, x] * 0.6 + fine[y, x] * 0.4
                img[y, x] = PAL["g3" if v > 0.52 else "g2"]
            else:
                img[y, x] = PAL["w2" if (x + int(fine[y, x] * 9)) % 13 or y % 5 else "w3"]
    for y in range(1, H - 1):                           # sandy shore
        for x in range(1, W - 1):
            if inside(x, y) and not all(inside(a, b) for a, b in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1))):
                img[y, x] = PAL["d5"]
    lx, ly = SPOTS["lake"]
    for y in range(H):
        for x in range(W):
            d = math.hypot((x - lx) / 17, (y - ly - 3) / 9) + (fine[y, x] - 0.5) * 0.35
            if d < 0.85:
                img[y, x] = PAL["w3" if (x + y * 3) % 11 else "w4"]
            elif d < 1.0:
                img[y, x] = PAL["d5"]
    for name, dash in (("forest", "d4"), ("lake", "d4"), ("hills", "d4"), ("practice", "d4")):
        (x0, y0), (x1, y1) = SPOTS["base"], SPOTS[name]
        steps = int(math.hypot(x1 - x0, y1 - y0))
        for i in range(8, steps - 8):
            if i % 5 < 3:
                t = i / steps
                bend = math.sin(t * math.pi) * 5
                x, y = int(x0 + (x1 - x0) * t), int(y0 + (y1 - y0) * t - bend)
                img[y, x:x + 2] = PAL["c3"]
    fx, fy = SPOTS["forest"]
    trees = []
    for i in range(46):
        a, r = _hash(i, 1, 3) * math.tau, math.sqrt(_hash(i, 2, 3))
        trees.append((int(fx + math.cos(a) * r * 24), int(fy + math.sin(a) * r * 19)))
    for x, y in sorted(trees, key=lambda p: p[1]):
        if math.hypot(x - fx, (y - fy) * 1.2) < 9 or not (4 < x < W - 5 and 8 < y < H - 3):
            continue
        for i in range(7):
            half = i // 2 + 1
            img[y - 6 + i, x - half:x + half] = PAL["p1"]
            img[y - 6 + i, x - half:x] = PAL["p3"]
        img[y + 1, x - 1:x + 1] = PAL["k2"]
    hx, hy = SPOTS["hills"]
    for dx, dy, s in ((-15, -2, 9), (13, -4, 10), (0, -7, 8), (-19, 11, 7), (18, 10, 8)):
        cx, cy = hx + dx, hy + dy
        for i in range(s):
            for x in range(cx - i, cx + i + 1):
                if 0 <= x < W and 0 <= cy - s + i < H:
                    c = "s5" if i < s * 0.3 else "s3" if x < cx else "s1"
                    img[cy - s + i, x] = PAL[c]
    # Paper edge.
    for y in range(H):
        for x in range(W):
            e = min(x, y, W - 1 - x, H - 1 - y)
            if e < 3:
                img[y, x] = PAL["c3" if e else "k2"]
    return img


def build(out_dir):
    plum = ("r0", "r1", "r2", "r3", "r4")
    teal = ("ink", "teal0", "teal1", "teal2", "teal3")
    brick = ("d0", "d1", "red0", "red", "d5")
    pictures = {
        "map_table": map_table(), "map_post": map_post(), "plot": plot(), "plot_sign": plot_sign(),
        "house_wood": building(76, 44, 42, "wood", teal, seed=1),
        "house_stone": building(92, 46, 46, "stone", plum, seed=2),
        "house_big": building(96, 76, 44, "plaster", brick, floors=2, seed=3),
        "logs": logs(), "stones": stones(), "wood_icon": wood_icon(), "stone_icon": stone_icon(),
        "world_map": world_map(),
    }
    for name, img in pictures.items():
        save(img, os.path.join(out_dir, name + ".png"))
