"""The loading picture: people of the Hush standing in a lavender field, with
the game's name. Run build_all.py to regenerate.

It is 480x270 and gets scaled up to cover the whole screen, so wide phones cut
off the top and bottom, and tablets cut off the sides. Everything that matters
stays inside x 60-420, y 30-240."""

import math
import os

import numpy as np
from PIL import Image, ImageDraw

from hush import hush_frame
from pixel import PAL, _hash, hexc, value_noise

W, H = 480, 270
HORIZON = 160
MOON = (338, 112, 54)  # centre and radius of the pale disc behind the big Hush

NIGHT = hexc("#130c22")
SKY = [NIGHT, hexc("#1d1334"), hexc("#2a1c49"), PAL["v0"], hexc("#4a3677"), PAL["v1"],
       hexc("#7455a0"), hexc("#9a70b4"), hexc("#c192c6")]
BLOOM = [hexc("#1d1334"), hexc("#2a1c49"), PAL["v0"], hexc("#4a3677"), PAL["v1"], hexc("#6c53a7"),
         PAL["v2"], PAL["v3"], PAL["v4"]]
STEM = [hexc("#171a2c"), hexc("#1f2c3a"), hexc("#2b4246"), hexc("#3d5a50")]
DUST = [hexc("#2a1c49"), PAL["v0"], hexc("#4a3677"), PAL["v1"], hexc("#6c53a7"), PAL["v2"],
        hexc("#9377cf"), PAL["v3"]]
HOLLOW = hexc("#120a20")

BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0


def pick(ramp, v):
    return ramp[int(max(0, min(len(ramp) - 1, round(v))))]


def put(img, x, y, c):
    if 0 <= x < W and 0 <= y < H:
        img[y, x] = c


def sky(img):
    mx, my, r = MOON
    for y in range(H):
        for x in range(W):
            up = min(1.0, y / HORIZON)
            d = math.hypot(x - mx, y - my)
            v = up ** 1.5 * 5.2 + 2.6 * max(0.0, 1 - d / 190) ** 2
            v = math.floor(v + BAYER[y % 4][x % 4] * 0.8)
            img[y, x] = pick(SKY, v)
            if d < r:
                img[y, x] = hexc("#ead9f2") if d < r - 3 else hexc("#d6b6e0")
    # Marks on the disc, so it isn't a flat circle.
    for cx, cy, cr in [(-20, -26, 9), (12, -36, 5), (-34, 2, 6), (30, -14, 8)]:
        for y in range(my + cy - cr, my + cy + cr):
            for x in range(mx + cx - cr, mx + cx + cr):
                if math.hypot(x - mx - cx, y - my - cy) < cr:
                    img[y, x] = hexc("#dcc4e8")
    # Stars, away from the disc.
    for k in range(70):
        x, y = int(_hash(k, 1, 5) * W), int(_hash(k, 2, 5) * 95)
        if math.hypot(x - mx, y - my) > r + 34:
            img[y, x] = PAL["v3"] if k % 5 == 0 else hexc("#4a3677")
    # Two lines of hills.
    for base, amp, seed, c in [(150, 15, 3, hexc("#5a4390")), (158, 10, 8, hexc("#3a2a5e"))]:
        for x in range(W):
            a = sum(math.sin(x / (61.0 / n) + seed * n * 1.7) / n for n in (1, 2, 3))
            for y in range(int(base - amp * 0.5 - a * amp * 0.45), HORIZON + 4):
                img[y, x] = c


def spike(img, x, y, size, shade, seed):
    """One lavender flower: a stem with a bloom of little dabs, tip upward."""
    lean = (_hash(seed, 1, 21) - 0.5) * size * 0.35
    bloom = size * 0.62
    n = int(size)
    for i in range(n):
        t = i / max(1, n - 1)  # 0 at the ground, 1 at the tip
        cx = x + lean * t * t
        yy = int(y - i)
        if i < n - bloom:
            put(img, int(cx), yy, pick(STEM, shade * 0.45))
            continue
        k = (i - (n - bloom)) / bloom
        wide = size * 0.1 * math.sin(math.pi * min(1.0, 0.25 + k * 0.75)) ** 0.7
        if size > 14 and int(i / (size * 0.07)) % 2 == 0:
            wide *= 0.6  # the bloom sits in whorls
        for xx in range(int(math.floor(cx - wide)), int(math.floor(cx + wide)) + 1):
            side = (xx - cx) / max(0.6, wide)
            v = shade - 1.9 + k * 3.4 + side * 0.8 + (_hash(xx, yy, seed) - 0.5) * 1.2
            put(img, xx, yy, pick(BLOOM, v))


def field_row(img, y, seed):
    """One line of lavender across the field, y = where it meets the ground."""
    near = (y - HORIZON) / (H + 20 - HORIZON)  # 0 at the horizon, 1 up close
    size = 4 + near ** 1.2 * 62
    step = max(1.5, size * 0.21)
    x = -10.0
    k = 0
    while x < W + 10:
        k += 1
        x += step * (0.6 + 0.8 * _hash(k, 1, seed))
        # Planted in rows that run toward the horizon, with dark gaps between.
        lane = (x - 236) / (near * 150 + 7) + 0.5
        gap = abs((lane % 1.0) - 0.5) * 2
        if gap > 0.74:
            continue
        s = size * (0.74 + 0.4 * _hash(k, 2, seed)) * (1.05 - 0.3 * gap)
        glow = max(0.0, 1 - abs(x - MOON[0]) / 230)
        shade = 4.6 - near * 4.2 + glow * 1.6 - gap * 1.6
        spike(img, x, y + _hash(k, 3, seed) * 3, s, shade, seed * 1000 + k)


def limb_depth(x, y, points):
    """How deep (x, y) is inside a limb: 1 on its spine, 0 at its edge. The
    limb runs through points (x, y, radius)."""
    best = -9.0
    for (ax, ay, ar), (bx, by, br) in zip(points, points[1:]):
        vx, vy = bx - ax, by - ay
        t = max(0.0, min(1.0, ((x - ax) * vx + (y - ay) * vy) / max(1e-6, vx * vx + vy * vy)))
        r = ar + (br - ar) * t
        best = max(best, 1 - math.hypot(x - ax - vx * t, y - ay - vy * t) / r)
    return best


def big_hush(img):
    """The person in front: a body of lavender dust, blowing apart."""
    ox, oy = 340, 0
    # Drawn back to front, each a chain of (x, y, radius).
    parts = [
        [(0, 118, 7), (1, 140, 8)],                                     # neck
        [(-13, 143, 10), (2, 140, 11), (16, 144, 10)],                  # shoulders
        [(1, 144, 15), (2, 172, 15), (2, 236, 21)],                     # body
        [(-19, 144, 8), (-27, 174, 6.5), (-24, 204, 5.5), (-20, 236, 6)],  # arms, hanging
        [(22, 145, 8), (31, 176, 6.5), (29, 206, 5.5), (25, 236, 6)],
        [(0, 95, 18), (0, 106, 15)],                                    # head
    ]
    clump = value_noise(150, H, 9, 77)
    ragged = value_noise(150, H, 3, 78)
    for n, part in enumerate(parts):
        for y in range(70, 236):
            for x in range(-60, 70):
                d = limb_depth(x, y, part)
                rough = (ragged[y][x + 70] - 0.5) * 0.5
                # The right side is coming loose.
                rough += (ragged[y][x + 70] - 0.45) * 0.5 * max(0.0, min(1.0, x / 26))
                d += rough
                grain = _hash(x, y, 4)
                if d <= 0 or (d < 0.14 and grain < 0.4):
                    continue
                # Lit from the upper left, darker down in the field.
                v = 5.4 - (y - 78) / 158 * 3.4 - x * 0.03
                v += (clump[y][x + 70] - 0.5) * 2.2 + (ragged[y][x + 70] - 0.5) * 1.3 + (grain - 0.5) * 0.9
                if d < 0.3:
                    v -= 1.9 if n < 5 or x > 0 else 0.6  # rims, so arms and body read apart
                if n < 3 and math.hypot(x / 17, (y - 126) / 13) < 1:
                    v -= 2.2  # shade under the head
                if n == 2:
                    v -= 1.1
                put(img, ox + x, oy + y, pick(DUST, v))
    face(img, ox - 1, 101)
    # Dust streaming away from the head and shoulder.
    for k in range(420):
        t = _hash(k, 1, 61) ** 1.5
        y0 = 84 + _hash(k, 2, 61) * 92
        wide = 17 if y0 < 122 else 34
        x = ox + wide + t * 92
        y = y0 - t * 44 + math.sin(t * 7 + y0 * 0.08) * 6 * t
        if _hash(k, 3, 61) < 1 - t * 0.72:
            c = pick(DUST, 5.6 - t * 2.2 - _hash(k, 4, 61) * 2.4)
            put(img, int(x), int(y), c)
            if t < 0.35 and k % 2:
                put(img, int(x) + 1, int(y), c)


def face(img, cx, cy):
    """A pale mask in the dust: brows lifted in pain, hollow eyes, a wail."""
    skin = [PAL["v1"], PAL["v2"], hexc("#9377cf"), PAL["v3"], hexc("#bda6ea"), PAL["v4"]]
    for y in range(-19, 21):
        for x in range(-14, 15):
            jaw = 13.5 - max(0, y) * 0.24 - max(0, -y - 8) * 0.35
            d = math.hypot(x / jaw, y / 20.0)
            if d > 1 or (d > 0.86 and _hash(x, y, 9) < 0.5):
                continue
            v = 4.6 - x * 0.09 - max(0, y) * 0.05 - d ** 3 * 2.4 + (_hash(x, y, 12) - 0.5) * 0.9
            if abs(abs(x) - 9) < 3 and 2 < y < 12:
                v -= 1.6  # sunken cheeks
            if x in (1, 2) and -5 < y < 4:
                v -= 1.2  # side of the nose
            put(img, cx + x, cy + y, pick(skin, v))
    for side in (-1, 1):
        for x in range(2, 12):
            # Brow: high in the middle, falling outward.
            by = int(-10 + (x - 2) * 0.55)
            put(img, cx + side * x, cy + by, PAL["v0"])
            put(img, cx + side * x, cy + by + 1, PAL["v1"] if x > 9 else hexc("#4a3677"))
        for y in range(-7, 3):
            for x in range(-5, 6):
                if math.hypot(x / 4.4, (y + 2.4 - side * x * 0.28) / 3.4) < 1:
                    put(img, cx + side * 6 + x, cy + y, HOLLOW)
        # Tears.
        for y in range(2, 14):
            if _hash(side, y, 3) < 0.85:
                put(img, cx + side * (6 + y // 7), cy + y, hexc("#efe6fb"))
    for y in range(5, 18):
        for x in range(-6, 7):
            d = math.hypot(x / 4.6, (y - 11.2) / 6.2)
            if d < 1:
                put(img, cx + x, cy + y, HOLLOW)
            elif d < 1.28:
                put(img, cx + x, cy + y, PAL["v1"])


# --- Lettering -------------------------------------------------------------
# Every letter is a few strokes on a grid that is 10 high: (thickness, points).
# Thick downstrokes, thin upstrokes and small feet, like an old book.
def _arc(cx, cy, rx, ry, a0, a1, n=20):
    return [(cx + rx * math.cos(math.radians(a0 + (a1 - a0) * i / n)),
             cy + ry * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]


THICK, THIN = 1.75, 0.75


def _foot(x, y, w=1.7):
    return (THIN, [(x - w, y), (x + w, y)])


GLYPHS = {
    "L": (6.8, [(THICK, [(1.9, 0), (1.9, 10)]), _foot(1.9, 0), (THIN, [(0.3, 10), (6.3, 10), (6.5, 7.6)])]),
    "A": (8.8, [(THIN, [(4.3, 0), (1.3, 10)]), (THICK, [(4.4, 0.2), (7.4, 10)]), (THIN, [(2.3, 6.7), (6.4, 6.7)]),
                _foot(1.3, 10, 1.2), _foot(7.4, 10, 1.5)]),
    "V": (8.8, [(THICK, [(1.5, 0), (4.4, 9.8)]), (THIN, [(7.5, 0), (4.5, 10)]), _foot(1.5, 0, 1.5), _foot(7.5, 0, 1.2)]),
    "E": (6.9, [(THICK, [(1.9, 0), (1.9, 10)]), (THIN, [(0.3, 0), (6.0, 0), (6.2, 2.2)]), (THIN, [(1.9, 4.9), (5.0, 4.9)]),
                (THIN, [(5.0, 3.9), (5.0, 5.9)]), (THIN, [(0.3, 10), (6.3, 10), (6.5, 7.6)])]),
    "N": (9.2, [(THIN, [(1.5, 0), (1.5, 10)]), (THICK, [(1.7, 0.2), (7.4, 9.8)]), (THIN, [(7.6, 0), (7.6, 10)]),
                _foot(1.2, 0, 1.1), _foot(1.5, 10, 1.3), _foot(7.6, 0, 1.3)]),
    "D": (8.7, [(THICK, [(1.9, 0), (1.9, 10)]), (THIN, [(0.3, 0), (3.2, 0)] + _arc(3.2, 5, 4.4, 5, -90, 90) + [(0.3, 10)]),
                (THICK, _arc(3.0, 5, 4.2, 4.6, -48, 48))]),
    "R": (8.4, [(THICK, [(1.9, 0), (1.9, 10)]), (THIN, [(0.3, 0), (3.4, 0)] + _arc(3.4, 2.6, 2.9, 2.6, -90, 90) + [(1.9, 5.2)]),
                (THICK, _arc(3.3, 2.6, 2.7, 2.2, -45, 45)), (THICK, [(3.7, 5.3), (6.9, 9.8)]), _foot(1.9, 10), _foot(7.3, 10, 0.9)]),
    "H": (9.2, [(THICK, [(1.9, 0), (1.9, 10)]), (THICK, [(7.2, 0), (7.2, 10)]), (THIN, [(1.9, 4.9), (7.2, 4.9)]),
                _foot(1.9, 0), _foot(1.9, 10), _foot(7.2, 0), _foot(7.2, 10)]),
    "U": (9.0, [(THICK, [(1.9, 0), (1.9, 6.4)]), (THIN, [(1.9, 6.4)] + _arc(4.6, 6.6, 2.8, 3.5, 180, 0) + [(7.4, 0)]),
                (THICK, _arc(4.7, 6.4, 2.7, 3.1, 180, 118)), _foot(1.9, 0), _foot(7.4, 0, 1.3)]),
    "S": (6.8, [(THIN, _arc(3.3, 2.6, 2.4, 2.6, -25, -200)), (THICK, [(1.2, 2.9), (2.2, 4.3), (4.4, 5.7), (5.5, 7.2)]),
                (THIN, _arc(3.3, 7.3, 2.5, 2.7, -20, 155)), (THIN, [(5.6, 0.2), (5.6, 2.6)]), (THIN, [(0.9, 7.4), (0.9, 9.9)])]),
    "T": (8.0, [(THICK, [(4.0, 0), (4.0, 10)]), (THIN, [(0.6, 2.3), (0.8, 0), (7.2, 0), (7.4, 2.3)]), _foot(4.0, 10)]),
    "&": (9.0, [(THIN, _arc(3.8, 2.3, 1.9, 2.3, 60, -220)), (THICK, [(2.3, 3.2), (7.4, 9.9)]),
                (THIN, [(4.9, 4.2), (2.6, 5.4)] + _arc(3.3, 7.6, 2.5, 2.4, 230, 60) + [(6.4, 7.4), (7.6, 4.9)]),
                (THIN, [(6.6, 4.9), (8.5, 4.9)])]),
    " ": (3.6, []),
}


def text_mask(text, height, gap=0.9):
    """Draws the text 8x too big, then keeps the pixels that are mostly full."""
    k = 8
    u = height / 10.8 * k
    width = sum(GLYPHS[c][0] + gap for c in text) - gap
    im = Image.new("L", (int(width * u) + 2 * k, int(height * k) + k), 0)
    d = ImageDraw.Draw(im)
    x0 = 0.0
    for ch in text:
        adv, strokes = GLYPHS[ch]
        for thick, pts in strokes:
            r = thick * u / 2
            p = [((x0 + a) * u + k * 0.5, (b + 0.42) * u) for a, b in pts]
            d.line(p, fill=255, width=max(1, int(round(r * 2))), joint="curve")
            if len(pts) > 2:
                for a, b in (p[0], p[-1]):
                    d.ellipse([a - r, b - r, a + r, b + r], fill=255)
        x0 += adv + gap
    im = im.resize((im.width // k, im.height // k), Image.BOX)
    return np.asarray(im) > 118


def lettering(img, text, cx, y0, height, ramp, crumble=0.0, seed=1):
    m = text_mask(text, height)
    h, w = m.shape
    x0 = cx - w // 2
    solid = m.copy()
    loose = []
    for y in range(h):
        for x in range(w):
            if m[y, x] and crumble:
                t = max(0.0, x / w - 0.45) / 0.55
                if _hash(x, y, seed) < crumble * t * t:
                    solid[y, x] = False
                    if _hash(x, y, seed + 1) < 0.55:
                        f = _hash(x, y, seed + 2)
                        loose.append((x + int(4 + f * 30 * t), y - int(f * 15 * t), f))
    # Dark edge first, so the name reads on any part of the sky.
    for y in range(h):
        for x in range(w):
            if solid[y, x]:
                for dx in (-1, 0, 1):
                    for dy in (-1, 0, 1, 2):
                        put(img, x0 + x + dx, y0 + y + dy, NIGHT)
    for y in range(h):
        for x in range(w):
            if solid[y, x]:
                put(img, x0 + x, y0 + y, pick(ramp, (1 - y / h) * (len(ramp) - 1) + (BAYER[y % 4][x % 4] - 0.5) * 0.7))
    for x, y, f in loose:
        put(img, x0 + x, y0 + y, pick(ramp, (1 - f) * (len(ramp) - 1)))


def title_picture():
    img = np.zeros((H, W, 4), dtype=np.uint8)
    img[:, :, 3] = 255
    sky(img)
    img[HORIZON + 2:, :] = hexc("#1a1130")
    people = [(168, 184, 1, 2), (106, 194, 0, 0), (262, 188, 0, 5), (418, 191, 1, 6)]
    y = HORIZON + 3.0
    k = 0
    big_done = False
    while y < H + 26:
        k += 1
        for px, py, body, f in people:
            if y - (1.3 + (y - HORIZON) * 0.085) < py <= y:
                s = hush_frame(body, f)
                for j in range(s.shape[0]):
                    for i in range(s.shape[1]):
                        if s[j, i, 3]:
                            put(img, px - 14 + i, py - 30 + j, s[j, i])
        if y > 212 and not big_done:
            big_hush(img)
            big_done = True
        field_row(img, y, 200 + k)
        y += 1.3 + (y - HORIZON) * 0.085
    lettering(img, "LAVENDER", 172, 63, 32, [PAL["v2"], PAL["v3"], PAL["v4"], PAL["wht"]])
    lettering(img, "& THE HUSH", 172, 103, 21, [PAL["v2"], PAL["v3"], PAL["v4"]], crumble=0.42, seed=4)
    return img


def build(out_dir):
    im = Image.fromarray(title_picture()[:, :, :3], "RGB")
    # Its own folder with a .gdignore: the engine reads this file as it is, so
    # it must not be packed into the game a second time as a texture.
    os.makedirs(f"{out_dir}/splash", exist_ok=True)
    open(f"{out_dir}/splash/.gdignore", "w").close()
    im.quantize(64, method=Image.MEDIANCUT, dither=Image.NONE).save(f"{out_dir}/splash/title.png", optimize=True)
