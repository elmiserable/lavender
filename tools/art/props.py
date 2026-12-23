"""Objects that stand up out of the ground: trees, rocks, plants, the house.
Each one is its own PNG, drawn with its feet at the bottom centre, so the
game can sort them by their y position (things lower on screen are drawn in
front). Shading comes from a light in the top-left."""

import math

import numpy as np

from pixel import (PAL, CLEAR, canvas, value_noise, rng_grid, outline, blob_shade,
                   paste, save, _hash, hexc)


def circles_height(circles, jitter=None):
    """Height field made from overlapping round lumps (good for leaves/bushes).
    jitter(x, y) can push the edge in/out so silhouettes look leafy."""
    def fn(x, y):
        best = 0.0
        for cx, cy, r in circles:
            d = math.hypot(x + 0.5 - cx, y + 0.5 - cy)
            rr = r + (jitter(x, y) if jitter else 0)
            if d < rr:
                best = max(best, math.sqrt(1 - (d / rr) ** 2) * (0.6 + r / 40))
        return best
    return fn


def leafy_jitter(seed, amt=2.2):
    n = value_noise(64, 80, 3, seed)
    return lambda x, y: (n[min(79, y), min(63, x)] - 0.5) * amt * 2


def tree_oak(seed=1):
    W, H = 48, 64
    img = canvas(W, H)
    # Trunk with flared roots, lit from the left.
    for y in range(36, 61):
        flare = max(0, y - 55)
        x0, x1 = 20 - flare, 28 + flare
        for x in range(x0, x1):
            t = (x - x0) / max(1, x1 - x0 - 1)
            c = PAL["k4"] if t < 0.25 else PAL["k3"] if t < 0.6 else PAL["k2"] if t < 0.85 else PAL["k1"]
            if (x * 7 + y * 3) % 11 == 0 and 0.2 < t < 0.8:
                c = PAL["k2"]
            img[y, x] = c
    for y in range(36, 42):  # canopy shadow on the trunk
        for x in range(20, 28):
            img[y, x] = PAL["k1"] if y < 40 else PAL["k2"]
    noise = value_noise(W, H, 2, seed + 40)
    circles = [(24, 22, 17), (13, 28, 10), (35, 28, 10), (24, 11, 10),
               (16, 16, 8), (33, 17, 8), (24, 32, 11)]
    canopy = blob_shade(circles_height(circles, leafy_jitter(seed)), W, H,
                        [PAL["l0"], PAL["l1"], PAL["l2"], PAL["l3"], PAL["l4"], PAL["l5"]],
                        noise=noise, noise_amt=0.35, ao_bottom=0.25)
    paste(img, canopy, 0, 0)
    # Leaf sparkle highlights on the lit side.
    r = np.random.default_rng(seed)
    for _ in range(14):
        x, y = int(r.integers(8, 30)), int(r.integers(4, 24))
        if img[y, x, 3] and tuple(img[y, x]) == PAL["l4"]:
            img[y, x] = PAL["l5"]
    return outline(img)


def tree_pine(seed=2):
    W, H = 32, 60
    img = canvas(W, H)
    for y in range(44, 57):
        for x in range(14, 18):
            img[y, x] = [PAL["k3"], PAL["k3"], PAL["k2"], PAL["k1"]][x - 14]
    ramp = [PAL["p0"], PAL["p1"], PAL["p2"], PAL["p3"], PAL["p4"]]
    noise = value_noise(W, H, 2, seed)
    # Stacked cones: each tier is wider at the bottom, darker underneath.
    tiers = [(4, 18, 6), (12, 28, 9), (20, 38, 12), (28, 48, 14)]
    for top, bot, half in tiers:
        for y in range(top, bot):
            t = (y - top) / (bot - top)
            w = half * (0.25 + 0.75 * t)
            wob = 1.2 * math.sin(y * 1.7 + seed)
            for x in range(W):
                dx = x + 0.5 - 16
                if abs(dx) <= w + (wob if t > 0.7 else 0):
                    lit = -dx / (w + 1) * 0.6 + 0.55 - t * 0.35 + (noise[y, x] - 0.5) * 0.4
                    if t > 0.85:
                        lit -= 0.3
                    i = int(round(max(0, min(1, lit)) * 4))
                    img[y, x] = ramp[i]
    img[3, 16] = PAL["p4"]
    return outline(img)


def bush(seed=3, berries=False):
    W, H = 26, 20
    circles = [(13, 11, 8), (7, 13, 6), (19, 13, 6), (13, 7, 5)]
    img = blob_shade(circles_height(circles, leafy_jitter(seed, 1.4)), W, H,
                     [PAL["l0"], PAL["l1"], PAL["l2"], PAL["l3"], PAL["l4"], PAL["l5"]],
                     noise=value_noise(W, H, 2, seed), noise_amt=0.3, ao_bottom=0.3)
    if berries:
        r = np.random.default_rng(seed)
        for _ in range(6):
            x, y = int(r.integers(5, 21)), int(r.integers(5, 15))
            if img[y, x, 3]:
                img[y, x] = PAL["red"]
                if y + 1 < H and img[y + 1, x, 3]:
                    img[y + 1, x] = PAL["red0"]
    return outline(img)


def rock(w=22, h=16, seed=4):
    pts = [(_hash(i, 0, seed) * w, _hash(i, 1, seed) * h * 0.8) for i in range(6)]

    def height(x, y):
        cx, cy = w / 2, h * 0.58
        dx, dy = (x + 0.5 - cx) / (w / 2 - 1), (y + 0.5 - cy) / (h / 2 - 1)
        d = dx * dx + dy * dy * 1.3
        if d >= 1:
            return 0
        # Faceted: snap height to the nearest of a few points so the rock
        # gets flat planes instead of a smooth ball.
        k = min(range(len(pts)), key=lambda i: (x - pts[i][0]) ** 2 + (y - pts[i][1]) ** 2)
        return math.sqrt(1 - d) * 0.9 + _hash(k, 3, seed) * 0.08
    img = blob_shade(height, w, h, [PAL["s0"], PAL["s1"], PAL["s2"], PAL["s3"], PAL["s4"]],
                     light=(-0.6, -0.9, 0.7), ao_bottom=0.2)
    # A little moss on top.
    for x in range(w):
        for y in range(h):
            if img[y, x, 3]:
                if _hash(x // 2, 0, seed + 9) > 0.55 and (y == 0 or not img[y - 1, x, 3]):
                    img[y, x] = PAL["g3"]
                    if y + 1 < h and img[y + 1, x, 3]:
                        img[y + 1, x] = PAL["g2"]
                break
    return outline(img)


def stump():
    W, H = 18, 14
    img = canvas(W, H)
    for y in range(4, 13):
        for x in range(2, 16):
            t = (x - 2) / 13
            c = PAL["k4"] if t < 0.2 else PAL["k3"] if t < 0.6 else PAL["k2"] if t < 0.9 else PAL["k1"]
            img[y, x] = c
    for y in range(1, 7):  # top cut, an ellipse with rings
        for x in range(2, 16):
            dx, dy = (x + 0.5 - 9) / 7, (y + 0.5 - 4) / 3
            d = dx * dx + dy * dy
            if d < 1:
                img[y, x] = PAL["k5"] if d < 0.15 or 0.45 < d < 0.6 else PAL["k4"]
    img[12, 1] = img[12, 16] = PAL["k2"]
    return outline(img)


def lavender_plant(seed=5):
    W, H = 18, 20
    img = canvas(W, H)
    r = np.random.default_rng(seed)
    # Grey-green leaves at the base.
    for y in range(13, 19):
        for x in range(3, 13):
            if abs(x + 0.5 - 9) < (y - 11) * 0.9:
                img[y, x] = PAL["g2"] if (x + y) % 3 else PAL["g1"]
    for i in range(7):
        x = 4 + i * 1.6 + r.random() * 0.8
        top = int(2 + r.integers(0, 5) + abs(i - 3))
        lean = (i - 3) * 0.25
        for y in range(top, 15):
            xx = int(round(x + lean * (15 - y) * 0.3))
            if 0 <= xx < W:
                if y < top + 5:
                    img[y, xx] = PAL["v3"] if (y - top) % 2 == 0 else PAL["v2"]
                    if xx + 1 < W and y % 2:
                        img[y, xx + 1] = PAL["v1"]
                else:
                    img[y, xx] = PAL["g3"]
        tx = int(round(x + lean * (15 - top) * 0.3))
        if 0 <= tx < W:
            img[top, tx] = PAL["v4"]
    return outline(img)


def fence_h():
    """One 16px fence piece: post on the left, two rails going right."""
    W, H = 18, 18
    img = canvas(W, H)
    for y in range(3, 16):  # post
        for x in range(1, 5):
            img[y, x] = [PAL["k5"], PAL["k4"], PAL["k3"], PAL["k2"]][x - 1]
    img[2, 2] = img[2, 3] = PAL["k4"]
    for ry in (6, 11):  # rails
        for x in range(5, 18):
            img[ry, x] = PAL["k4"]
            img[ry + 1, x] = PAL["k3"]
            img[ry + 2, x] = PAL["k1"]
    return outline(img)


def fence_post():
    W, H = 6, 18
    img = canvas(W, H)
    for y in range(3, 16):
        for x in range(1, 5):
            img[y, x] = [PAL["k5"], PAL["k4"], PAL["k3"], PAL["k2"]][x - 1]
    img[2, 2] = img[2, 3] = PAL["k4"]
    return outline(img)


def fence_v():
    """A fence running north-south: seen end-on, so posts with a thin rail."""
    W, H = 6, 18
    img = canvas(W, H)
    for y in range(0, 16):
        img[y, 2] = PAL["k4"]
        img[y, 3] = PAL["k2"]
    for y in range(3, 16):
        for x in range(1, 5):
            img[y, x] = [PAL["k5"], PAL["k4"], PAL["k3"], PAL["k2"]][x - 1] if y > 9 else img[y, x]
    return outline(img)


def lamp_post():
    W, H = 12, 34
    img = canvas(W, H)
    for y in range(10, 32):
        img[y, 5] = PAL["s2"]
        img[y, 6] = PAL["s1"]
    for x in range(3, 9):
        img[31, x] = PAL["s1"]
        img[30, x] = PAL["s2"]
    # Lantern box.
    for y in range(3, 11):
        for x in range(2, 10):
            edge = x in (2, 9) or y in (3, 10)
            img[y, x] = PAL["s1"] if edge else (PAL["glow"] if x < 6 else PAL["glow0"])
    for x in range(1, 11):
        img[2, x] = PAL["s2"]
    img[1, 5] = img[1, 6] = PAL["s2"]
    return outline(img)


def crate():
    W, H = 16, 16
    img = canvas(W, H)
    for y in range(1, 15):
        for x in range(1, 15):
            top = y < 5
            if top:
                c = PAL["k5"] if (x + y) % 5 else PAL["k4"]
            else:
                c = PAL["k4"] if x < 4 else PAL["k3"] if x < 12 else PAL["k2"]
                if y in (5, 10):
                    c = PAL["k2"]
            img[y, x] = c
    for i in range(1, 15):  # diagonal brace on the front
        y = 14 - int(i * 9 / 14)
        if 5 < y < 14:
            img[y, i] = PAL["k5"]
    return outline(img)


def barrel():
    W, H = 14, 18
    img = canvas(W, H)
    for y in range(2, 17):
        bulge = 1 if 5 < y < 13 else 0
        for x in range(2 - bulge, 12 + bulge):
            t = (x - 1) / 11
            c = PAL["k4"] if t < 0.3 else PAL["k3"] if t < 0.7 else PAL["k2"]
            if y in (5, 12):
                c = PAL["s2"] if t < 0.5 else PAL["s1"]
            img[y, x] = c
    for y in range(1, 4):
        for x in range(2, 12):
            dx, dy = (x + 0.5 - 7) / 5, (y + 0.5 - 2.5) / 1.6
            if dx * dx + dy * dy < 1:
                img[y, x] = PAL["k5"] if dy < 0 else PAL["k4"]
    return outline(img)


def flowers(kind):
    W, H = 10, 8
    img = canvas(W, H)
    cols = {0: ("wht", "yel"), 1: ("pink", "wht"), 2: ("yel", "yel0"), 3: ("v3", "v4")}[kind]
    spots = [(2, 3), (6, 2), (4, 5), (8, 5)]
    for x, y in spots:
        img[y + 1, x] = PAL["g1"]
        img[y + 2, x] = PAL["g2"] if y + 2 < H else img[y + 1, x]
        img[y, x] = PAL[cols[0]]
        img[y, x - 1] = PAL[cols[0]] if kind != 3 else PAL["v2"]
        img[y - 1, x] = PAL[cols[1]]
    return img


def tuft():
    W, H = 10, 8
    img = canvas(W, H)
    blades = [(2, 3, -1), (4, 1, 0), (5, 2, 1), (7, 3, 1)]
    for bx, top, lean in blades:
        for y in range(top, 7):
            x = bx + (lean if y < top + 2 else 0)
            img[y, x] = PAL["g4"] if y < top + 2 else PAL["g3"]
        img[top, bx + lean] = PAL["g5"]
    for x in range(1, 9):
        img[7, x] = PAL["g1"]
    return img


def house():
    """A small cottage seen from the front-top: stone footing, plaster and
    timber walls, a plum shingle roof, chimney, door and two windows."""
    W, H = 96, 114
    img = canvas(W, H)
    wall_top, wall_bot = 52, 106
    # Stone footing.
    for y in range(wall_bot - 6, wall_bot):
        for x in range(6, 90):
            brick = ((x + (y // 3) * 4) % 8 == 0) or y % 3 == 0
            img[y, x] = PAL["s1"] if brick else (PAL["s3"] if x < 30 else PAL["s2"])
    # Plaster walls with timber frame.
    for y in range(wall_top, wall_bot - 6):
        for x in range(8, 88):
            c = PAL["c2"] if x < 40 else PAL["c1"] if x > 80 else PAL["c2"]
            if (x * 5 + y * 3) % 17 == 0:
                c = PAL["c1"]
            if x in (8, 9, 46, 47, 86, 87) or y in (wall_top, wall_top + 1):
                c = PAL["k2"] if x % 2 else PAL["k3"]
            img[y, x] = c
    # Shadow under the roof overhang.
    for y in range(wall_top, wall_top + 4):
        for x in range(8, 88):
            img[y, x] = PAL["c0"] if y < wall_top + 3 else PAL["c1"]
    # Door, a little taller than the player.
    for y in range(64, wall_bot - 4):
        for x in range(39, 55):
            c = PAL["k3"] if x < 47 else PAL["k2"]
            if x in (39, 54) or y == 64:
                c = PAL["k1"]
            if (x - 39) % 4 == 0:
                c = PAL["k2"]
            img[y, x] = c
    img[84, 51] = img[84, 52] = PAL["yel"]
    for x in range(37, 57):  # doorstep
        img[wall_bot - 4, x] = PAL["s4"]
        img[wall_bot - 3, x] = PAL["s3"]
        img[wall_bot - 2, x] = PAL["s2"]
    # Windows.
    for wx in (18, 64):
        for y in range(66, 82):
            for x in range(wx, wx + 14):
                frame = x in (wx, wx + 13) or y in (66, 81) or x == wx + 6 or y == 73
                d = (x - wx) - (y - 66)
                glass = PAL["w3"] if 2 <= d <= 4 or d == 8 else PAL["w2"] if y < 74 else PAL["w1"]
                c = PAL["k2"] if frame else glass
                img[y, x] = c
        for x in range(wx - 1, wx + 15):  # sill
            img[82, x] = PAL["k4"]
            img[83, x] = PAL["k2"]
        for x in range(wx, wx + 14):  # flower box
            img[84, x] = PAL["v3"] if x % 3 else PAL["pink"]
    # Roof: a big front slope with shingle rows, darker toward the eaves.
    roof_top, roof_bot = 6, wall_top + 4
    for y in range(roof_top, roof_bot):
        t = (y - roof_top) / (roof_bot - roof_top)
        inset = int((1 - t) * 10)
        for x in range(2 + inset, 94 - inset):
            row = (y - roof_top) // 4
            off = 0 if row % 2 else 3
            c = PAL["r3"] if t < 0.3 else PAL["r2"]
            if (y - roof_top) % 4 == 3:
                c = PAL["r1"]
            elif (x + off) % 6 == 0:
                c = PAL["r1"]
            elif (y - roof_top) % 4 == 0 and t < 0.6:
                c = PAL["r4"]
            if x > 94 - inset - 5:
                c = PAL["r1"] if (y - roof_top) % 4 != 3 else PAL["r0"]
            img[y, x] = c
    for x in range(10, 86):  # ridge cap
        img[roof_top, x] = PAL["r4"]
        img[roof_top + 1, x] = PAL["r3"]
    for x in range(2, 94):  # eave edge
        img[roof_bot - 1, x] = PAL["r0"]
        img[roof_bot - 2, x] = PAL["r1"]
    # Chimney.
    for y in range(0, 20):
        for x in range(70, 80):
            c = PAL["s3"] if x < 74 else PAL["s2"]
            if y % 4 == 3 or (x + (y // 4) * 3) % 5 == 0:
                c = PAL["s1"]
            img[y, x] = c
    for x in range(69, 81):
        img[0, x] = PAL["s4"]
    return outline(img)


TALL_GRASS = 4  # how many different clumps


def tall_grass():
    """Clumps of knee-high grass, side by side (each 14x15). Drawn standing up,
    so they can sway, part around whoever walks through, and burn."""
    W, H = 14, 15
    sheet = canvas(W * TALL_GRASS, H)
    for k in range(TALL_GRASS):
        r = np.random.default_rng(60 + k)
        img = canvas(W, H)
        order = r.permutation(11)
        for i in order:
            root = 2 + i * 0.95
            height = int(r.integers(5, 12)) - int(abs(i - 5) * 0.5)
            lean = (i - 5) * 0.32 + r.uniform(-0.9, 0.9)
            back = i % 3 == 0
            for step in range(max(4, height)):
                t = step / max(4, height)
                x = int(round(root + lean * t * t * 2.2))
                y = H - 1 - step
                if not 0 <= x < W:
                    continue
                if t < 0.25:
                    c = PAL["g1"] if i % 2 else hexc("#40794a")
                elif t < 0.6:
                    c = PAL["g1"] if back else PAL["g2"]
                elif t < 0.85:
                    c = PAL["g2"] if back else PAL["g3"]
                else:
                    c = PAL["g3"] if back else PAL["g4"]
                img[y, x] = c
            if k == 2 and i % 4 == 1:  # a few seed heads
                img[max(0, y), min(W - 1, max(0, x))] = PAL["g5"]
        paste(sheet, img, k * W, 0)
    return sheet


def flame_sheet():
    """Small flames for burning grass: four frames of 10x14."""
    W, H = 10, 14
    sheet = canvas(W * 4, H)
    for f in range(4):
        for y in range(H):
            up = y / (H - 1.0)  # 0 at the tip, 1 at the ground
            for x in range(W):
                heat = -9.0
                for cx, tall, phase in ((4.8, 1.0, 0.0), (1.9, 0.5, 2.0), (7.8, 0.62, 4.1)):
                    tip = 1.0 - tall * (0.86 + 0.14 * math.sin(f * 1.57 + phase))
                    if up < tip:
                        continue
                    k = (up - tip) / max(0.05, 1.0 - tip)
                    wob = math.sin(y * 0.8 + f * 1.57 + phase) * 0.9 * (1 - k)
                    half = 2.3 * math.sin(min(1.0, k * 1.15) * math.pi * 0.62) + 0.35
                    heat = max(heat, 1.0 - abs(x + 0.5 - cx - wob) / half + k * 0.35)
                if y > H - 4 and _hash(x, y, 77 + f) < (y - (H - 4)) * 0.3:
                    continue  # ragged at the bottom, so it sits in the grass
                if heat > 0.0:
                    sheet[y, f * W + x] = PAL["glow"] if heat > 1.12 else PAL["yel"] if heat > 0.85 \
                        else PAL["glow0"] if heat > 0.5 else hexc("#e2662f") if heat > 0.2 else PAL["red"]
    return sheet


def shadow(w, h):
    """Soft-edged oval shadow: two alpha steps, which keeps the pixel look."""
    img = canvas(w, h)
    for y in range(h):
        for x in range(w):
            dx, dy = (x + 0.5 - w / 2) / (w / 2), (y + 0.5 - h / 2) / (h / 2)
            d = dx * dx + dy * dy
            if d < 1:
                img[y, x] = (30, 16, 52, 90 if d > 0.55 else 140)
    return img


def light_texture(size=128):
    img = canvas(size, size)
    for y in range(size):
        for x in range(size):
            d = math.hypot(x + 0.5 - size / 2, y + 0.5 - size / 2) / (size / 2)
            if d < 1:
                a = (1 - d) ** 1.6
                a = round(a * 40) / 40
                img[y, x] = (255, 255, 255, int(a * 255))
    return img


def noise_picture(size=128):
    """Plain random greys. shaders/noise.gdshaderinc turns them into soft noise."""
    grey = np.random.default_rng(5).integers(0, 256, (size, size), dtype=np.uint8)
    return np.dstack([grey, grey, grey, np.full_like(grey, 255)])


def build(out_dir):
    save(tree_oak(1), f"{out_dir}/tree_oak.png")
    save(tree_oak(7), f"{out_dir}/tree_oak2.png")
    save(tree_pine(2), f"{out_dir}/tree_pine.png")
    save(bush(3), f"{out_dir}/bush.png")
    save(bush(9, berries=True), f"{out_dir}/bush_berry.png")
    save(rock(22, 16, 4), f"{out_dir}/rock.png")
    save(rock(13, 10, 8), f"{out_dir}/rock_small.png")
    save(stump(), f"{out_dir}/stump.png")
    save(lavender_plant(5), f"{out_dir}/lavender.png")
    save(fence_h(), f"{out_dir}/fence_h.png")
    save(fence_v(), f"{out_dir}/fence_v.png")
    save(fence_post(), f"{out_dir}/fence_post.png")
    save(lamp_post(), f"{out_dir}/lamp.png")
    save(crate(), f"{out_dir}/crate.png")
    save(barrel(), f"{out_dir}/barrel.png")
    save(house(), f"{out_dir}/house.png")
    for k in range(4):
        save(flowers(k), f"{out_dir}/flowers{k}.png")
    save(tuft(), f"{out_dir}/tuft.png")
    save(tall_grass(), f"{out_dir}/grass_tall.png")
    save(flame_sheet(), f"{out_dir}/flame.png")
    save(shadow(16, 6), f"{out_dir}/shadow.png")
    save(noise_picture(), f"{out_dir}/noise.png")
    save(light_texture(), f"{out_dir}/light.png")
