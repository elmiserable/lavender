"""Small helpers shared by the art generators: the palette, tileable noise,
outlines and shading. Everything is plain numpy arrays of RGBA uint8."""

import math

import numpy as np
from PIL import Image


def hexc(h, a=255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


# One palette for the whole game. Shadows lean blue/purple, highlights lean
# warm yellow, so colours stay rich instead of going grey.
PAL = {
    "ink": hexc("#21182e"),        # darkest outline
    # grass
    "g0": hexc("#24473b"), "g1": hexc("#356b41"), "g2": hexc("#4c8a48"),
    "g3": hexc("#67a650"), "g4": hexc("#8fc45c"), "g5": hexc("#c2e070"),
    # earth / soil
    "d0": hexc("#2e1f2a"), "d1": hexc("#4a2f30"), "d2": hexc("#6a4436"),
    "d3": hexc("#8b5d40"), "d4": hexc("#ad7c4e"), "d5": hexc("#cfa064"),
    # clay
    "clay0": hexc("#8f4a3a"), "clay1": hexc("#b0644a"), "clay2": hexc("#cd8260"), "clay3": hexc("#e6a880"),
    # stone
    "s0": hexc("#2f2c40"), "s1": hexc("#4d4a62"), "s2": hexc("#6e6c84"),
    "s3": hexc("#9391a6"), "s4": hexc("#bdbccb"), "s5": hexc("#e2e0e8"),
    # water
    "w0": hexc("#1b2a5a"), "w1": hexc("#22407a"), "w2": hexc("#2c5f99"),
    "w3": hexc("#3d84b8"), "w4": hexc("#62afd2"), "w5": hexc("#c9f0f0"),
    # wood
    "k0": hexc("#2a1a24"), "k1": hexc("#4a2b2d"), "k2": hexc("#6e4134"),
    "k3": hexc("#935c3e"), "k4": hexc("#b98150"), "k5": hexc("#dcaa6c"),
    # leaves
    "l0": hexc("#162d33"), "l1": hexc("#1f4a3e"), "l2": hexc("#2c6a46"),
    "l3": hexc("#41894b"), "l4": hexc("#66a852"), "l5": hexc("#9dcc62"),
    # pine (cooler)
    "p0": hexc("#14262e"), "p1": hexc("#1a3a3c"), "p2": hexc("#235345"),
    "p3": hexc("#33704f"), "p4": hexc("#4f915a"),
    # lavender
    "v0": hexc("#3a2a5e"), "v1": hexc("#5a4390"), "v2": hexc("#7f64be"),
    "v3": hexc("#a68ae0"), "v4": hexc("#d2c0f5"),
    # roof (plum slate)
    "r0": hexc("#2a1a35"), "r1": hexc("#45284d"), "r2": hexc("#633a63"),
    "r3": hexc("#845079"), "r4": hexc("#a86e8f"),
    # roof (straw yellow)
    "t0": hexc("#5a3a2a"), "t1": hexc("#7a4f30"), "t2": hexc("#a8722f"),
    "t3": hexc("#cf9a3c"), "t4": hexc("#ecc562"),
    # plaster
    "c0": hexc("#7d6a73"), "c1": hexc("#a8928c"), "c2": hexc("#cdb7a2"),
    "c3": hexc("#eadbbf"),
    # skin
    "sk0": hexc("#8a4f4a"), "sk1": hexc("#c27a62"), "sk2": hexc("#e8a982"),
    "sk3": hexc("#f6cfa6"),
    # accents
    "red": hexc("#c9484f"), "red0": hexc("#8a2c3f"), "yel": hexc("#f2c94c"),
    "yel0": hexc("#c98a34"), "wht": hexc("#f4efe6"), "pink": hexc("#e88aa6"),
    "teal0": hexc("#1d4a55"), "teal1": hexc("#266a6e"), "teal2": hexc("#33918a"),
    "teal3": hexc("#58b7a0"), "glow": hexc("#ffe3a0"), "glow0": hexc("#f0a850"),
}

CLEAR = (0, 0, 0, 0)


def canvas(w, h):
    return np.zeros((h, w, 4), dtype=np.uint8)


def save(img, path):
    Image.fromarray(img, "RGBA").save(path)


def _hash(ix, iy, seed):
    n = (ix * 374761393 + iy * 668265263 + seed * 2147483647) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFF) / 65535.0


def value_noise(w, h, cell, seed, period=None):
    """Smooth noise in 0..1. With period set it wraps every `period` pixels,
    so tiles built from it join without seams."""
    out = np.zeros((h, w), dtype=np.float32)
    for y in range(h):
        for x in range(w):
            fx, fy = x / cell, y / cell
            ix, iy = int(math.floor(fx)), int(math.floor(fy))
            tx, ty = fx - ix, fy - iy
            tx = tx * tx * (3 - 2 * tx)
            ty = ty * ty * (3 - 2 * ty)
            n = period // cell if period else None

            def g(a, b):
                if n:
                    a, b = a % n, b % n
                return _hash(a, b, seed)

            a = g(ix, iy) + (g(ix + 1, iy) - g(ix, iy)) * tx
            b = g(ix, iy + 1) + (g(ix + 1, iy + 1) - g(ix, iy + 1)) * tx
            out[y, x] = a + (b - a) * ty
    return out


def rng_grid(w, h, seed):
    return np.array([[_hash(x, y, seed) for x in range(w)] for y in range(h)],
                    dtype=np.float32)


def darker(c, amt=0.55):
    """Shadow version of a colour: darker and shifted toward purple."""
    r, g, b, a = c
    return (int(r * amt * 0.92), int(g * amt * 0.85), int(min(255, b * amt + 18)), a)


def outline(img, color=None, selective=True, diagonal=False):
    """Adds a 1px outline around opaque pixels. Selective = the outline takes
    a dark version of the colour it touches, which reads softer than black."""
    h, w = img.shape[:2]
    out = img.copy()
    alpha = img[:, :, 3] > 0
    offs = [(-1, 0), (1, 0), (0, -1), (0, 1)]
    if diagonal:
        offs += [(-1, -1), (1, -1), (-1, 1), (1, 1)]
    for y in range(h):
        for x in range(w):
            if alpha[y, x]:
                continue
            for dx, dy in offs:
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and alpha[ny, nx]:
                    if selective and color is None:
                        c = darker(tuple(int(v) for v in img[ny, nx]), 0.35)
                        ink = PAL["ink"]
                        out[y, x] = ((c[0] + ink[0]) // 2, (c[1] + ink[1]) // 2,
                                     (c[2] + ink[2]) // 2, 255)
                    else:
                        out[y, x] = color or PAL["ink"]
                    break
    return out


def blob_shade(mask_fn, w, h, ramp, light=(-0.55, -0.75, 0.6), noise=None,
               noise_amt=0.0, ao_bottom=0.0):
    """Shades a soft 3D blob. mask_fn(x, y) returns a height 0..1 (0 = outside).
    The surface normal comes from the height field, so any lumpy shape gets
    believable light from the top-left. ramp = list of colours dark..light."""
    hm = np.zeros((h, w), dtype=np.float32)
    for y in range(h):
        for x in range(w):
            hm[y, x] = mask_fn(x, y)
    img = canvas(w, h)
    lx, ly, lz = light
    ln = math.sqrt(lx * lx + ly * ly + lz * lz)
    lx, ly, lz = lx / ln, ly / ln, lz / ln
    for y in range(h):
        for x in range(w):
            if hm[y, x] <= 0:
                continue
            gx = hm[y, min(w - 1, x + 1)] - hm[y, max(0, x - 1)]
            gy = hm[min(h - 1, y + 1), x] - hm[max(0, y - 1), x]
            nx, ny, nz = -gx * 2.2, -gy * 2.2, 1.0
            nn = math.sqrt(nx * nx + ny * ny + nz * nz)
            d = (nx * lx + ny * ly + nz * lz) / nn
            d = d * 0.75 + hm[y, x] * 0.35
            if noise is not None:
                d += (noise[y, x] - 0.5) * noise_amt
            if ao_bottom:
                d -= ao_bottom * (y / h)
            i = int(round(max(0.0, min(1.0, d)) * (len(ramp) - 1)))
            img[y, x] = ramp[i]
    return img


def paste(dst, src, ox, oy):
    """Alpha-over paste (binary alpha, as pixel art should be)."""
    h, w = src.shape[:2]
    for y in range(h):
        for x in range(w):
            if src[y, x, 3] == 0:
                continue
            X, Y = ox + x, oy + y
            if 0 <= X < dst.shape[1] and 0 <= Y < dst.shape[0]:
                dst[Y, X] = src[y, x]


def from_ascii(rows, keys):
    h = len(rows)
    w = max(len(r) for r in rows)
    img = canvas(w, h)
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if ch in keys:
                img[y, x] = keys[ch]
    return img
