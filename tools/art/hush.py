"""Art for the simple Hush enemies: people taken over by the lavender. Their
bodies have turned to lavender dust with a rough, unsteady shape, and a
suffering face still shows through. Run build_all.py to regenerate.

hush.png is a grid: one row per body (hunched, standing, crawling), 8 frames
each. Every frame redraws the ragged edge from scratch, so flipping through
them, in any order, makes the outline crumble and re-form, while the face
stays readable."""

import math

from pixel import PAL, _hash, canvas, hexc, paste, save, value_noise

W, H = 28, 32
GROUND = 29  # the row their feet touch
FRAMES = 8

# Lavender, from deep shade to pale bloom.
RAMP = [PAL["v0"], hexc("#4a3677"), PAL["v1"], hexc("#6c53a7"), PAL["v2"],
        hexc("#9377cf"), PAL["v3"]]

# Each body is a few overlapping round lumps: (x, y, radius x, radius y).
# The first is always the head, which carries the face.
BODIES = [
    # Hunched over, shoulders pulled up around the head.
    [(13.0, 13.5, 5.6, 5.8), (14.0, 23.0, 8.0, 6.5), (19.0, 18.5, 4.8, 4.6), (7.5, 20.5, 3.4, 5.0)],
    # Standing, head hanging to one side, arms limp.
    [(13.0, 8.0, 5.2, 5.8), (14.0, 18.0, 5.8, 6.5), (14.5, 25.0, 5.0, 4.8), (8.0, 20.0, 2.4, 5.2),
     (20.5, 20.0, 2.4, 5.2)],
    # Crawling, dragging itself along by the arms.
    [(8.5, 18.0, 5.4, 5.6), (17.0, 22.5, 7.0, 5.0), (23.0, 25.5, 4.2, 3.2), (6.0, 26.5, 3.6, 2.4)],
]

# The faces, drawn on the head: one person per body, each with two moments
# of the same pain. Brows lift in the middle, eyes are hollow and weeping.
# # = hollow, = = brow, - = shaded skin, o = lit skin, t = tear streak
FACES = [
    # Wailing.
    [["..oooooo.",
      ".oo=o=oo.",
      "o==ooo==o",
      "o##ooo##o",
      "o##o-o##o",
      "ot-ooo-to",
      "ot-###-o.",
      ".o-###-t.",
      "..-###-..",
      "...---..."],
     ["..oooooo.",
      ".oo=o=oo.",
      "o==ooo==o",
      "o##ooo##o",
      "o##o-o##o",
      "ot-ooo-to",
      "o--ooo--.",
      ".t-###-t.",
      "..-###-..",
      "...---..."]],
    # Eyes squeezed shut, teeth clenched, weeping.
    [[".ooooo...",
      "ooo=o=oo.",
      "oo=ooo=oo",
      "o=ooooo=o",
      "o-##o##-o",
      "o#too-t#o",
      "oot-o-too",
      ".-#####-.",
      ".-#t#t#..",
      "..-----.."],
     [".ooooo...",
      "ooo=o=oo.",
      "oo=ooo=oo",
      "o=ooooo=o",
      "o-##o##-o",
      "o#too-t#o",
      "oot-o-too",
      "..-###-..",
      ".-#ooo#..",
      "..-----.."]],
    # Exhausted: heavy eyes sinking outward, mouth dragged down.
    [["..ooooo..",
      ".oo=o=oo.",
      "o==ooo==o",
      "oo#ooo#oo",
      "o##o-o##o",
      "o#t-o-t#o",
      "oot---too",
      "..-###-..",
      ".-#---#..",
      "..-----.."],
     ["..ooooo..",
      ".oo=o=oo.",
      "o==ooo==o",
      "ooooooooo",
      "oo#o-o#oo",
      "o#t-o-t#o",
      "oot---too",
      "..-###-..",
      ".-#####-.",
      ".-#---#-."]],
]


def _ring_noise(angle, steps, seed):
    """Smooth noise around a circle (0..1), so an outline has no seam."""
    t = (angle / math.tau % 1.0) * steps
    i = int(t)
    k = t - i
    k = k * k * (3 - 2 * k)
    a = _hash(i % steps, 0, seed)
    b = _hash((i + 1) % steps, 0, seed)
    return a + (b - a) * k


def hush_frame(body, f):
    img = canvas(W, H)
    phase = math.tau * f / FRAMES
    lumps = []
    for i, (cx, cy, rx, ry) in enumerate(BODIES[body]):
        # Each lump leans and swells on its own beat; higher ones sway more.
        loose = (28.0 - cy) / 18.0
        cx += math.sin(phase + i * 2.1) * 1.3 * loose
        cy += math.cos(phase + i * 1.4) * 0.6
        swell = 1.0 + 0.07 * math.sin(phase * 2 + i * 1.7)
        lumps.append((cx, cy, rx * swell, ry / swell))

    # Patches of light and shade, drifting slowly over the body.
    clump = value_noise(W, H, 4, body * 5 + 90 + f // 4)
    for y in range(H):
        for x in range(W):
            depth = 0.0
            for i, (cx, cy, rx, ry) in enumerate(lumps):
                dx, dy = (x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry
                ang = math.atan2(dy, dx)
                # Broad dents that stay, plus ragged teeth new every frame.
                edge = 0.86 + 0.24 * _ring_noise(ang, 7, body * 31 + i)
                edge += 0.34 * (_ring_noise(ang, 17, body * 97 + i * 13 + f * 7 + 5) - 0.5)
                depth = max(depth, 1.0 - math.hypot(dx, dy) / edge)
            if depth <= 0.0 or y > GROUND:
                continue
            grain = _hash(x, y, body * 11 + 3)
            flicker = _hash(x, y, body * 11 + f * 17 + 41)
            # The rim is loose dust with holes in it.
            if depth < 0.13 and flicker < 0.35:
                continue
            # Pale on top, deep shade below and inside.
            top = min(cy - ry for cx, cy, rx, ry in lumps)
            light = 1.04 - (y - top) / (GROUND - top) * 0.62 - (x - 14.0) * 0.014
            light -= max(0.0, depth - 0.25) * 0.55
            light += (clump[y][x] - 0.5) * 0.55
            light += (grain - 0.5) * 0.20 + (flicker - 0.5) * 0.10
            if depth < 0.13:
                light -= 0.22
            i = int(round(max(0.0, min(1.0, light)) * (len(RAMP) - 1)))
            img[y, x] = RAMP[i]

    # The face, a little pale mask in the dust. It moves with the head.
    hx, hy = lumps[0][0], lumps[0][1]
    face = FACES[body][1 if f in (3, 4) else 0]
    fx, fy = int(round(hx - 4.5)), int(round(hy - 4.5))
    skin = {"#": hexc("#170f2a"), "=": hexc("#4a3677"), "-": PAL["v2"], "o": PAL["v3"], "t": PAL["v4"]}
    for j, row in enumerate(face):
        for i, ch in enumerate(row):
            # Its edge crumbles like the rest of the dust.
            if ch == "o" and i in (0, 8) and _hash(i, j, f * 5 + body) < 0.4:
                continue
            if ch in skin:
                img[fy + j, fx + i] = skin[ch]

    # Crumbs that have come loose around it.
    for k in range(7):
        a = _hash(k, f // 2, body * 7 + 60) * math.tau
        cx, cy, rx, ry = lumps[k % len(lumps)]
        r = 1.12 + _hash(k, f, body + 70) * 0.35
        x, y = int(cx + math.cos(a) * rx * r), int(cy + math.sin(a) * ry * r)
        if 0 <= x < W and 0 <= y < GROUND and img[y, x, 3] == 0:
            img[y, x] = RAMP[2 + k % 4]
    return img


def hush_sheet():
    sheet = canvas(W * FRAMES, H * len(BODIES))
    for body in range(len(BODIES)):
        for f in range(FRAMES):
            paste(sheet, hush_frame(body, f), f * W, body * H)
    return sheet


def build(out_dir):
    save(hush_sheet(), f"{out_dir}/hush.png")
