"""Art for the combat test area: a training dummy and a campfire.

Both are plain placeholders, drawn in the same palette as the rest of the
game. Run build_all.py to regenerate."""

import math

from pixel import PAL, _hash, canvas, outline, paste, save


def dummy():
    """A straw target on a wooden post (16x26). Anchor at bottom-centre."""
    W, H = 16, 26
    img = canvas(W, H)
    # Post.
    for y in range(12, 25):
        img[y, 7] = PAL["k4"]
        img[y, 8] = PAL["k2"]
    # Cross bar for the arms.
    for x in range(0, 16):
        img[10, x] = PAL["k4"] if x < 8 else PAL["k3"]
        img[11, x] = PAL["k2"]
    # Straw body: a rounded sack.
    for y in range(7, 20):
        for x in range(3, 13):
            dx, dy = (x + 0.5 - 8) / 5, (y + 0.5 - 13.5) / 6.5
            d = dx * dx + dy * dy
            if d < 1:
                t = dx * -0.6 + dy * -0.7
                c = PAL["d5"] if t > 0.35 else PAL["d4"] if t > -0.2 else PAL["d3"]
                if _hash(x, y, 11) > 0.82:
                    c = PAL["yel"]
                img[y, x] = c
    # Rope belt.
    for x in range(3, 13):
        if img[15, x, 3]:
            img[15, x] = PAL["k1"]
    # Head: a smaller sack with a stitched cross target.
    for y in range(0, 8):
        for x in range(4, 12):
            dx, dy = (x + 0.5 - 8) / 4, (y + 0.5 - 4) / 4
            d = dx * dx + dy * dy
            if d < 1:
                t = dx * -0.6 + dy * -0.7
                img[y, x] = PAL["c3"] if t > 0.3 else PAL["c2"] if t > -0.3 else PAL["c1"]
    for i in range(-2, 3):
        img[4, 8 + i] = PAL["red"]
        img[4 + i, 8] = PAL["red"]
    img[25, 6] = img[25, 9] = PAL["k2"]
    for x in range(6, 10):
        img[24, x] = PAL["k3"]
    return outline(img)


def campfire_frame(f):
    """One frame of a small campfire (16x20): stone ring, logs, flames."""
    W, H = 16, 20
    img = canvas(W, H)
    # Logs crossing, under the flames.
    for i in range(11):
        y = 17 - (i * 3) // 10
        img[y, 2 + i] = PAL["k4"] if i % 3 else PAL["k3"]
        img[y, 13 - i] = PAL["k2"]
        img[y + 1, 2 + i] = PAL["k1"]
    # Flames: a teardrop whose outline flickers with the frame number.
    # Hot white/yellow at the bottom middle, orange then red at the edges.
    for y in range(1, 16):
        for x in range(2, 14):
            ny = (y - 1) / 14.0  # 0 at the tip, 1 at the base
            wob = math.sin(y * 0.9 + f * 1.7) * 1.1 * (1 - ny)
            half = 3.6 * math.sin(min(1.0, ny * 1.1) * math.pi * 0.6) + 0.3
            dx = abs(x + 0.5 - 8 - wob)
            if dx < half:
                r = dx / half
                heat = (1 - r) * 0.6 + ny * 0.6
                img[y, x] = PAL["wht"] if heat > 0.95 else PAL["glow"] if heat > 0.78 \
                    else PAL["yel"] if heat > 0.55 else PAL["glow0"] if heat > 0.3 else PAL["red"]
    # Sparks.
    for k in range(2):
        sx = 4 + int(_hash(f, k, 5) * 8)
        sy = int(_hash(f, k, 9) * 3)
        img[sy, sx] = PAL["glow"]
    out = outline(img)
    # Ring of stones in front (drawn after the outline so it stays crisp).
    for i in range(7):
        a = math.pi * (0.05 + 0.9 * i / 6)
        x = int(round(8 + math.cos(a) * 6.5)) - 1
        y = int(round(17 + math.sin(a) * 1.6))
        stone = canvas(3, 2)
        stone[0, :] = PAL["s3"]
        stone[1, :] = PAL["s1"]
        stone[0, 0] = PAL["s4"]
        paste(out, stone, x, y)
    return out


def campfire_sheet():
    frames = [campfire_frame(f) for f in range(4)]
    sheet = canvas(16 * 4, 20)
    for i, fr in enumerate(frames):
        paste(sheet, fr, i * 16, 0)
    return sheet


def build(out_dir):
    save(dummy(), f"{out_dir}/dummy.png")
    save(campfire_sheet(), f"{out_dir}/campfire.png")
    build_earth(out_dir)


def earth_spike_frame(h):
    """A jagged stone spike breaking out of the ground, `h` pixels tall
    (16x22 frame). Anchor bottom-centre."""
    W, H = 16, 22
    img = canvas(W, H)
    base = H - 3
    # Cracked earth around the base.
    for x in range(2, 14):
        if _hash(x, 0, 21) > 0.35:
            img[base + 1, x] = PAL["d2"]
        if 4 < x < 12:
            img[base + 2, x] = PAL["d1"]
    if h <= 0:
        return outline(img)
    # Main spike: a leaning triangle, lit from the left.
    for y in range(base - h, base + 1):
        t = (y - (base - h)) / max(1, h)  # 0 at the tip, 1 at the base
        half = 0.5 + t * 4.2
        cx = 8 + (1 - t) * 0.8
        for x in range(W):
            dx = x + 0.5 - cx
            if abs(dx) < half:
                rel = dx / half
                c = PAL["s4"] if rel < -0.45 else PAL["s3"] if rel < 0.05 else PAL["s2"] if rel < 0.6 else PAL["s1"]
                if t > 0.75 and _hash(x, y, 4) > 0.6:
                    c = PAL["d3"]  # soil stuck to the base
                img[y, x] = c
    # A smaller shard beside it.
    sh = h // 2
    for y in range(base - sh, base + 1):
        t = (y - (base - sh)) / max(1, sh)
        half = 0.4 + t * 1.8
        for x in range(W):
            dx = x + 0.5 - 12.5
            if abs(dx) < half and not img[y, x, 3]:
                img[y, x] = PAL["s2"] if dx < 0 else PAL["s1"]
    return outline(img)


def earth_spike_sheet():
    """Frames: rising (4 px, 10 px), full (16 px), crumbling (8 px)."""
    sheet = canvas(16 * 4, 22)
    for i, h in enumerate([5, 11, 17, 9]):
        paste(sheet, earth_spike_frame(h), i * 16, 0)
    return sheet


def build_earth(out_dir):
    save(earth_spike_sheet(), f"{out_dir}/earth_spike.png")
