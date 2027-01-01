"""Makes a normal map for the pictures in art/: a second picture that says
which way each pixel faces, so lights in the game (the sun, fires, attacks)
can shade the pixel art as if it had volume.

    python3 tools/art/normals.py            (or build_all.py for everything)

The shape is guessed from the picture itself: every silhouette is treated as
puffed up like a cushion, and brighter pixels as standing out a bit more. The
result is written next to the picture as <name>_n.png. Colours follow Godot's
rule: red = right, green = up, blue = toward you."""

import os

import numpy as np
from PIL import Image

# name: (frame width, frame height, puff, detail)
#   puff   - how round the whole shape is
#   detail - how much the drawn light and dark count as bumps
# Frame size (0, 0) = the whole picture is one frame.
PICTURES = {
    "tree_oak": (0, 0, 1.0, 1.6), "tree_oak2": (0, 0, 1.0, 1.6), "tree_pine": (0, 0, 1.0, 1.4),
    "bush": (0, 0, 1.0, 1.4), "bush_berry": (0, 0, 1.0, 1.4),
    "rock": (0, 0, 1.2, 0.8), "rock_small": (0, 0, 1.2, 0.8), "stump": (0, 0, 0.9, 1.0),
    "crate": (0, 0, 0.35, 1.4), "barrel": (0, 0, 1.1, 1.0), "lamp": (0, 0, 0.9, 0.8),
    "house": (0, 0, 0.25, 1.5), "dummy": (0, 0, 1.0, 0.8),
    "decoration_maker": (0, 0, 0.25, 1.5), "bench": (0, 0, 0.5, 1.2), "statue": (0, 0, 1.0, 0.8),
    **{f"ruin{i}": (0, 0, 0.35, 1.4) for i in range(1, 8)}, **{f"pillar{i}": (0, 0, 1.1, 0.8) for i in range(1, 4)},
    "logs": (0, 0, 0.9, 1.0), "stones": (0, 0, 1.0, 0.8), "map_table": (0, 0, 0.3, 1.0),
    "dead_tree": (40, 58, 0.8, 0.8), "rock_face": (42, 36, 1.0, 1.0), "clay_bank": (40, 24, 1.0, 0.8),
    "ore_vein": (38, 32, 1.0, 0.6), "clay_lumps": (0, 0, 1.0, 0.8), "ore_lumps": (0, 0, 1.0, 0.6),
    "hush": (28, 32, 1.1, 1.2), "player": (48, 48, 1.0, 0.8), "people": (48, 48, 1.0, 0.8),
    # The ground is flat, so only its drawn bumps count.
    "grass": (16, 16, 0.0, 0.8), "path": (16, 16, 0.0, 1.8), "soil": (16, 16, 0.0, 1.2), "earth": (16, 16, 0.0, 1.0),
}
MAX_PUFF = 7  # pixels from the edge after which a shape is flat on top


def _shift(a, dx, dy, fill):
    out = np.full_like(a, fill)
    h, w = a.shape[:2]
    out[max(0, dy):h + min(0, dy), max(0, dx):w + min(0, dx)] = \
        a[max(0, -dy):h - max(0, dy), max(0, -dx):w - max(0, dx)]
    return out


def _depth_inside(solid):
    """How many pixels each solid pixel is from the edge, up to MAX_PUFF."""
    depth = np.zeros(solid.shape, np.float32)
    left = solid.copy()
    for i in range(MAX_PUFF):
        depth += left
        sides = [_shift(left, dx, dy, False) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))]
        if i % 2:  # alternate, so the rings come out round instead of diamond
            sides += [_shift(left, dx, dy, False) for dx, dy in ((1, 1), (-1, 1), (1, -1), (-1, -1))]
        left = left & np.logical_and.reduce(sides)
    return depth


def _soften(a, weight, times):
    """Blurs `a`, counting only pixels where weight > 0."""
    for _ in range(times):
        total, count = a * weight, weight.copy()
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            total += _shift(a * weight, dx, dy, 0.0)
            count += _shift(weight, dx, dy, 0.0)
        a = np.where(weight > 0, total / np.maximum(count, 1e-6), a)
    return a


def frame_normals(rgba, puff, detail):
    solid = rgba[:, :, 3] > 127
    if not solid.any():
        return np.zeros(rgba.shape, np.uint8)
    weight = solid.astype(np.float32)
    light = rgba[:, :, :3].astype(np.float32) @ np.array([0.3, 0.59, 0.11], np.float32) / 255.0
    d = _depth_inside(solid) / MAX_PUFF
    round_top = np.sqrt(np.clip(1.0 - (1.0 - d) ** 2, 0, 1)) * MAX_PUFF
    height = _soften(round_top, weight, 2) * puff + _soften(light, weight, 1) * detail * 2.0
    outside = np.where(solid, height, 0.0) if puff else height
    gx = np.zeros_like(height)
    gy = np.zeros_like(height)
    for g, dx, dy in ((gx, 1, 0), (gy, 0, 1)):
        ahead = _shift(outside, -dx, -dy, np.nan)
        behind = _shift(outside, dx, dy, np.nan)
        if puff:
            ahead, behind = np.nan_to_num(ahead), np.nan_to_num(behind)
        else:  # see-through or missing neighbours don't make an edge
            seen_a = _shift(solid, -dx, -dy, False)
            seen_b = _shift(solid, dx, dy, False)
            ahead = np.where(seen_a, ahead, height)
            behind = np.where(seen_b, behind, height)
        g += (ahead - behind) * 0.5
    n = np.dstack([-gx, gy, np.full_like(height, 1.4)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    out = np.zeros(rgba.shape, np.uint8)
    out[:, :, :3] = np.round((n * 0.5 + 0.5) * 255)
    out[:, :, 3] = 255
    out[~solid] = (128, 128, 255, 255)
    return out


def build(out_dir):
    for name, (fw, fh, puff, detail) in PICTURES.items():
        img = np.array(Image.open(f"{out_dir}/{name}.png").convert("RGBA"))
        h, w = img.shape[:2]
        fw, fh = fw or w, fh or h
        out = np.zeros_like(img)
        for y in range(0, h, fh):
            for x in range(0, w, fw):
                out[y:y + fh, x:x + fw] = frame_normals(img[y:y + fh, x:x + fw], puff, detail)
        Image.fromarray(out[:, :, :3], "RGB").save(f"{out_dir}/{name}_n.png")


if __name__ == "__main__":
    build(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "art"))
