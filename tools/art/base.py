"""Pictures for the base and the trips: the map table, the map post, the
buildings, ruins and decorations, piles of logs and stone, everything
else you gather, and the world map."""

import math
import os
import random

import numpy as np

from pixel import PAL, canvas, from_ascii, outline, paste, save, value_noise, _hash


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


def sign_board(img, x0, y0):
    """The sign over the decoration maker's door: a bench."""
    board = canvas(17, 17)
    rect(board, 1, 1, 16, 15, "k4")
    rect(board, 1, 1, 16, 2, "k5")
    rect(board, 1, 13, 16, 15, "k2")
    rect(board, 3, 5, 14, 9, "ink")
    rect(board, 4, 6, 13, 8, "k5")
    for x in (4, 12):
        rect(board, x, 9, x + 1, 13, "ink")
    paste(img, outline(board), x0, y0)
    return img


def decoration_maker():
    img = building(84, 42, 44, "wood", ("t0", "t1", "t2", "t3", "t4"))
    return sign_board(img, 34, 34)


def ruin(W, H, seed, door=True):
    """What is left of a wall: a jagged top, moss, and maybe a doorway."""
    r = random.Random(seed)
    img = canvas(W, H)
    moss = value_noise(W, H, 12, seed)
    tops, level = [], H * 0.5
    for _ in range(0, W, 5):
        level = max(9, min(H - 3, level + r.randint(-7, 7)))
        tops += [int(level // 5 * 5)] * 5
    green = {"s1": "l1", "s2": "l2", "s3": "l3", "s4": "l3", "s5": "l4"}
    for x in range(2, W - 2):
        for y in range(H - tops[x], H - 1):
            row = y // 5
            joint = y % 5 == 4 or (x + (row % 2) * 5) % 10 == 0
            c = "s1" if joint else ["s2", "s3", "s3", "s4"][int(_hash((x + (row % 2) * 5) // 10, row, seed) * 4)]
            if y - (H - tops[x]) < 2:
                c = "s3" if joint else "s5"
            img[y, x] = PAL[green[c] if moss[y, x] > 0.62 else c]
    if door:
        img[max(0, H - 26):H - 1, W // 2 - 8:W // 2 + 8] = 0
    return outline(img)


def pillar(H, seed):
    img = canvas(16, H)
    for x, c in zip(range(4, 12), ("s4", "s5", "s4", "s3", "s3", "s2", "s2", "s1")):
        img[4:H - 5, x] = PAL[c]
    rect(img, 2, H - 6, 14, H - 1, "s2")
    rect(img, 2, H - 6, 14, H - 5, "s4")
    r = random.Random(seed)
    for x in range(4, 12):                              # broken off at the top
        img[4:4 + r.randint(0, 5), x] = 0
    for y in range(H // 2, H - 2):                      # ivy
        if r.random() < 0.6:
            img[y, 3 + r.randint(0, 3)] = PAL["l3"]
    return outline(img)


def bench():
    img = canvas(30, 16)
    rect(img, 2, 2, 28, 5, "k4")
    rect(img, 1, 7, 29, 11, "k5")
    rect(img, 1, 10, 29, 11, "k3")
    for x in (3, 25):
        rect(img, x, 11, x + 2, 15, "k2")
    return outline(img)


def statue():
    """A plain standing figure on a block, worn by the weather."""
    img = canvas(22, 44)
    rect(img, 2, 32, 20, 43, "s3")
    rect(img, 1, 32, 21, 34, "s5")
    rect(img, 1, 41, 21, 43, "s2")
    for y in range(13, 32):                             # a long robe
        half = 4 + (y - 13) // 7
        for x in range(11 - half, 11 + half):
            t = (x - 11 + half) / (2 * half)
            img[y, x] = PAL["s5" if t < 0.25 else "s4" if t < 0.6 else "s3" if t < 0.8 else "s2"]
    for x in (9, 12):                                   # folds
        img[21:32, x] = PAL["s2"]
    for y in range(4, 13):                              # the head
        for x in range(6, 16):
            if ((x - 10.6) / 4) ** 2 + ((y - 8) / 4.4) ** 2 < 1:
                img[y, x] = PAL["s5" if x < 9 else "s4" if x < 13 else "s2"]
    rect(img, 7, 18, 14, 20, "s5")                      # folded hands
    rect(img, 7, 20, 14, 21, "s2")
    for x, y in ((3, 36), (4, 37), (3, 38), (8, 29), (7, 30), (15, 40), (16, 39)):
        img[y, x] = PAL["l3"]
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


# --- What you gather -----------------------------------------------------
# The big sources have three looks side by side: untouched, hit, nearly done.

def frames(draw, w, h):
    img = canvas(w * 3, h)
    for i in range(3):
        img[:, i * w:(i + 1) * w] = outline(draw(i))
    return img


def limb(img, x0, y0, x1, y1, thick, thin):
    """A bare branch from (x0, y0) to its tip, lit from the left."""
    n = int(max(abs(x1 - x0), abs(y1 - y0))) + 1
    for i in range(n + 1):
        t = i / n
        cx, cy, r = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, thick + (thin - thick) * t
        for dy in range(-3, 4):
            for dx in range(-3, 4):
                if math.hypot(dx, dy) <= r:
                    x, y = int(cx + dx), int(cy + dy)
                    if 1 <= x < img.shape[1] - 1 and 1 <= y < img.shape[0] - 1:
                        img[y, x] = PAL["c1" if dx < -r * 0.3 else "c0" if dx < r * 0.4 else "k1"]


def dead_tree(stage):
    """Grey and bare; loses branches and cracks near the foot."""
    img = canvas(40, 58)
    limb(img, 20, 53, 19, 22, 3.4, 2.2)
    limb(img, 17, 54, 13, 55, 1.5, 0.5)
    limb(img, 23, 54, 27, 55, 1.5, 0.5)
    limb(img, 19, 24, 24, 5, 2.0, 0.5)
    limb(img, 19, 34, 7, 20, 1.8, 0.6)
    if stage < 2:
        limb(img, 20, 28, 33, 14, 1.8, 0.5)
        limb(img, 29, 18, 35, 19, 1.0, 0.4)
    if stage < 1:
        limb(img, 11, 25, 5, 27, 1.0, 0.4)
        limb(img, 21, 14, 14, 7, 1.0, 0.4)
    img[36:39, 19:21] = PAL["k0"]                       # a knothole
    for i in range(stage * 3):                          # the break
        img[46 - i % 2, 17 + i] = PAL["k5"]
        img[47 - i % 2, 17 + i] = PAL["k0"]
    return img


def boulderish(img, lumps, ramp, seed):
    h, w = img.shape[:2]
    for cx, cy, rx, ry in lumps:
        for y in range(1, h - 1):
            for x in range(1, w - 1):
                dx, dy = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry
                if abs(dx) ** 2.6 + abs(dy) ** 2.6 < 1:
                    lit = 0.5 - dx * 0.25 - dy * 0.42 + (_hash(x // 3, y // 2, seed) - 0.5) * 0.35
                    img[y, x] = PAL[ramp[int(max(0, min(0.99, lit)) * len(ramp))]]


def crack(img, points, dark, light=None):
    for (x0, y0), (x1, y1) in zip(points, points[1:]):
        n = max(abs(x1 - x0), abs(y1 - y0), 1)
        for i in range(n + 1):
            x, y = round(x0 + (x1 - x0) * i / n), round(y0 + (y1 - y0) * i / n)
            if img[y, x, 3]:
                img[y, x] = PAL[dark]
                if light and img[y, x - 1, 3]:
                    img[y, x - 1] = PAL[light]


ROCK_LUMPS = ((21, 19, 18, 15), (10, 25, 9, 9), (33, 25, 8, 9))


def rock_face(stage):
    img = canvas(42, 36)
    boulderish(img, ROCK_LUMPS, ("s1", "s2", "s3", "s4", "s5"), 5)
    crack(img, [(22, 5), (19, 12), (23, 18), (20, 26)], "s0", "s5")
    if stage > 0:
        crack(img, [(23, 18), (31, 15), (36, 21)], "s0", "s5")
        crack(img, [(19, 12), (10, 15), (8, 23)], "s0", "s5")
    if stage > 1:
        crack(img, [(20, 26), (12, 30)], "s0", "s5")
        crack(img, [(22, 21), (28, 27), (27, 33)], "s0", "s5")
        crack(img, [(21, 26), (21, 33)], "ink", "s0")
        crack(img, [(20, 12), (28, 8)], "ink", "s0")
    return img


CLAY = ("red0", "clay0", "clay1", "clay2", "clay3")


def clay_bank(stage):
    """A low reddish bank; water darkens it and makes it slump."""
    img = canvas(40, 24)
    top = 11 + stage * 2
    boulderish(img, ((20, 24 - top / 1.9, 18, 12 - stage * 1.5), (9, 17, 8, 6), (31, 17, 8, 6)), CLAY, 8)
    for y in range(24):                                 # layers in the clay
        for x in range(40):
            if img[y, x, 3] and (y + int(math.sin(x * 0.4) * 1.5)) % 5 == 0:
                img[y, x] = PAL["clay0"]
    for i in range(stage * 3):                          # wet streaks running down
        x = 8 + (i * 9) % 26
        for y in range(9 + i % 3, 21):
            if img[y, x, 3]:
                img[y, x] = PAL["red0"]
                img[y, x + 1] = PAL["w4" if y % 4 == 0 else "clay3"]
    return img


def ore_vein(stage):
    """Dark rock with metal in it, glowing hotter with every hit of fire."""
    img = canvas(38, 32)
    boulderish(img, ((19, 18, 16, 13), (9, 23, 8, 8), (30, 23, 7, 8)), ("s0", "s1", "s1", "s2", "s3"), 11)
    hot = (("teal2", "teal3"), ("red", "glow0"), ("glow0", "glow"))[stage]
    for line in ([(10, 12), (15, 17), (22, 14), (28, 19)], [(8, 24), (15, 23), (20, 27)],
                 [(23, 8), (25, 13)], [(25, 25), (32, 23)]):
        crack(img, line, hot[0])
        crack(img, [(x, y - 1) for x, y in line], hot[1])
    return img


def lumps(ramp, seed, shine=None):
    """A small pile you can push, like the logs and stones."""
    img = canvas(24, 17)
    for i, lump in enumerate(((6.5, 11.5, 5.5, 4.5), (17, 12, 6, 4.5), (12, 7, 6, 4.8))):
        boulderish(img, (lump,), ramp, seed + i)
        if shine:
            x, y = int(lump[0]), int(lump[1])
            crack(img, [(x - 3, y + 1), (x, y - 1), (x + 3, y)], shine[0])
            crack(img, [(x - 2, y - 1), (x + 1, y - 2)], shine[1])
    return outline(img)


def lump_icon(ramp, seed, shine=None):
    img = canvas(12, 10)
    boulderish(img, ((6, 5.4, 4.9, 3.8),), ramp, seed)
    if shine:
        img[3, 4:7] = PAL[shine]
    return outline(img)


def metal_icon():
    """A small bar."""
    img = canvas(12, 10)
    rect(img, 2, 5, 11, 8, "teal2")
    for i, y in enumerate((2, 3, 4)):
        img[y, 3 - i // 2:10 + i // 2] = PAL["teal3"]
    img[2, 4:8] = PAL["wht"]
    img[7, 2:11] = PAL["teal1"]
    return outline(img)


def blobs():
    """The shiny little blobs resources fly to you as. Across: wood, stone,
    clay, metal. Top row: a blob, bottom row: a crumb."""
    ramps = (("k2", "k4", "k5", "c3"), ("s1", "s3", "s4", "wht"),
             ("clay0", "clay1", "clay2", "sk3"), ("teal0", "teal2", "teal3", "w5"))
    img = canvas(9 * 4, 18)
    for i, (rim, dark, mid, light) in enumerate(ramps):
        for row, r in enumerate((2.4, 1.5)):
            for y in range(9):
                for x in range(9):
                    d = math.hypot(x - 4, y - 4)
                    if d < r + 0.95:
                        lit = -(x - 4) * 0.7 - (y - 4)
                        img[row * 9 + y, i * 9 + x] = PAL[
                            rim if d >= r else light if lit > r * 0.8 else mid if lit > -r * 0.5 else dark]
            img[row * 9 + 3 - (row == 0), i * 9 + 3] = PAL["wht"]
    return img


def element_signs():
    """The four elements as small signs, in the order earth, water, fire, air."""
    rows = {
        "earth": ("...........", "....sss....", "...sttss...", "..sttssss..", ".sttsssssu.", ".stsssssuu.",
                  ".ssssssuuu.", "..ssuuuuu..", "...........", "...........", "..........."),
        "water": (".....w.....", ".....w.....", "....wvw....", "....wvw....", "...wvvvw...", "..wvvvvvw..",
                  "..wvhvvvw..", "..wvhhvvw..", "...wvvvw...", "....www....", "..........."),
        "fire": ("....f......", "....ff.....", "...fff.f...", "..ffgf.ff..", "..fgggfff..", ".ffgygggf..",
                 ".fgyyyggff.", ".fgyyyygf..", "..fgyygff..", "...ffff....", "..........."),
        "air": ("...........", "......aaa..", ".........a.", ".aaaaaaaa..", "...........", ".aaaaaaaaa.",
                "..........a", ".aaaaa...a.", "......a.a..", "....aa.....", "..........."),
    }
    keys = {"s": PAL["d4"], "t": PAL["d5"], "u": PAL["d2"], "w": PAL["w3"], "v": PAL["w4"], "h": PAL["w5"],
            "f": PAL["red"], "g": PAL["glow0"], "y": PAL["glow"], "a": PAL["wht"]}
    img = canvas(13 * 4, 13)
    for i, name in enumerate(("earth", "water", "fire", "air")):
        cell = canvas(13, 13)
        paste(cell, from_ascii(rows[name], keys), 1, 1)
        img[:, i * 13:(i + 1) * 13] = outline(cell)
    return img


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
    pictures = {
        "map_table": map_table(), "map_post": map_post(),
        "decoration_maker": decoration_maker(), "bench": bench(), "statue": statue(),
        "ruin1": ruin(96, 46, 3), "ruin2": ruin(110, 56, 11), "ruin3": ruin(70, 34, 5, door=False),
        "ruin4": ruin(60, 30, 21, door=False), "ruin5": ruin(60, 40, 31), "ruin6": ruin(80, 44, 41),
        "ruin7": ruin(54, 28, 14, door=False),
        "pillar1": pillar(40, 422), "pillar2": pillar(30, 606), "pillar3": pillar(22, 394),
        "logs": logs(), "stones": stones(), "wood_icon": wood_icon(), "stone_icon": stone_icon(),
        "world_map": world_map(),
        "dead_tree": frames(dead_tree, 40, 58), "rock_face": frames(rock_face, 42, 36),
        "clay_bank": frames(clay_bank, 40, 24), "ore_vein": frames(ore_vein, 38, 32),
        "clay_lumps": lumps(CLAY, 30), "ore_lumps": lumps(("s0", "s1", "s2", "s3"), 40, ("teal2", "teal3")),
        "clay_icon": lump_icon(CLAY, 3, "clay3"), "metal_icon": metal_icon(),
        "element_signs": element_signs(), "blobs": blobs(),
    }
    for name, img in pictures.items():
        save(img, os.path.join(out_dir, name + ".png"))
