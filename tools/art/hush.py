"""Art for the simple Hush enemies: grey and black dusty beings with a rough,
unsteady shape. Run build_all.py to regenerate.

hush.png is a grid: one row per body shape (low heap, tall column, wide
drift), 8 frames each. Every frame redraws the ragged edge from scratch, so
flipping through them, in any order, makes the outline crumble and re-form
while the body underneath stays recognisable."""

import math

from pixel import _hash, canvas, hexc, paste, save, value_noise

W, H = 28, 28
FRAMES = 8

# Soot to ash. Nearly neutral on purpose: everything else in the game is
# colourful, so the lack of colour is what marks them as the Hush.
RAMP = [hexc(c) for c in
        ("#0e0d11", "#19181d", "#27262c", "#3a393f", "#55545a", "#77767b", "#9d9ca0")]

# Each body is a few overlapping round lumps: (x, y, radius x, radius y).
# The bottom of the picture is where it touches the ground.
BODIES = [
    [(13.5, 19.0, 8.0, 6.5), (11.0, 14.5, 5.0, 5.0), (17.5, 17.0, 5.0, 5.0)],
    [(14.0, 20.5, 6.0, 5.0), (13.0, 14.5, 5.0, 6.0), (15.0, 8.5, 3.8, 4.5)],
    [(9.0, 20.0, 6.0, 4.8), (17.0, 18.0, 7.0, 6.2), (21.5, 21.0, 4.5, 3.8)],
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
        loose = (24.0 - cy) / 14.0
        cx += math.sin(phase + i * 2.1) * 1.3 * loose
        cy += math.cos(phase + i * 1.4) * 0.6
        swell = 1.0 + 0.07 * math.sin(phase * 2 + i * 1.7)
        lumps.append((cx, cy, rx * swell, ry / swell))

    # Patches of ash and soot, drifting slowly over the body.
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
            if depth <= 0.0 or y > 25:
                continue
            grain = _hash(x, y, body * 11 + 3)
            flicker = _hash(x, y, body * 11 + f * 17 + 41)
            # The rim is loose dust with holes in it.
            if depth < 0.13 and flicker < 0.35:
                continue
            # Ash settles on top, soot sits below and inside.
            top = min(cy - ry for cx, cy, rx, ry in lumps)
            light = 0.86 - (y - top) / (24.0 - top) * 0.66 - (x - 14.0) * 0.014
            light -= max(0.0, depth - 0.25) * 0.55
            light += (clump[y][x] - 0.5) * 0.55
            light += (grain - 0.5) * 0.20 + (flicker - 0.5) * 0.10
            if depth < 0.13:
                light -= 0.22
            i = int(round(max(0.0, min(1.0, light)) * (len(RAMP) - 1)))
            img[y, x] = RAMP[i]

    # Crumbs that have come loose around it.
    for k in range(7):
        a = _hash(k, f // 2, body * 7 + 60) * math.tau
        cx, cy, rx, ry = lumps[k % len(lumps)]
        r = 1.12 + _hash(k, f, body + 70) * 0.35
        x, y = int(cx + math.cos(a) * rx * r), int(cy + math.sin(a) * ry * r)
        if 0 <= x < W and 0 <= y < 25 and img[y, x, 3] == 0:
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
