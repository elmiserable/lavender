"""A tiny 3D skeleton that is drawn as pixel art.

A pose is a dict of a few numbers (where the hips, hands and feet are, how
far the body leans...). `solve` turns it into joints: knees and elbows are
worked out so limbs always keep their length. `render` looks at those joints
from the game's 3/4 camera and draws them as shaded limbs in the palette.
Because the body is a real skeleton, one pose gives every direction.

Axes in a pose: f = forward, r = the character's own right, z = up, in art
pixels. The ground is z = 0."""

import math

import numpy as np

from pixel import PAL, canvas, darker

FW, FH = 48, 48
GROUND = 40            # row of the ground line inside a frame
SS = 4                 # drawn 4x bigger, then reduced to clean pixels
TILT = 0.36            # how much ground depth shows on screen (3/4 view)

# Body measurements.
THIGH, SHIN = 7.4, 7.4
UPPER_ARM, FOREARM = 5.4, 5.4
HIP_Z = 16.2
SPINE = 8.8
SHOULDER_W, HIP_W = 3.4, 1.7
ANKLE = 1.3
TOE = 2.1              # ankle to toe

RAMPS = {
    "tunic": ("teal0", "teal1", "teal2", "teal3"),
    "sleeve": ("teal0", "teal1", "teal2", "teal3"),
    "belt": ("k1", "k3", "k4", "k5"),
    "pants": ("k0", "k1", "k2", "k2"),
    "boot": ("k1", "k3", "k4", "k4"),
    "skin": ("sk0", "sk1", "sk2", "sk3"),
    "hair": ("k0", "k1", "k2", "k3"),
}
MATS = list(RAMPS)
RAMP_RGBA = np.array([[PAL[c] for c in RAMPS[m]] for m in MATS], dtype=np.uint8)

REST = {
    "hip": (0, 0, 0), "lean": 0.5, "bend": 0, "twist": 0, "hipyaw": 0,
    "lf": (0.3, -2.0, 0, 0), "rf": (-0.3, 2.0, 0, 0),
    "lh": (0.5, -4.5, -11.4), "rh": (0.3, 4.5, -11.4),
    "head": (0, 0, 0), "eyes": 1, "sway": (0, 0),
    # Seen from the side, the feet stand this much apart front to back, so
    # both legs show. From the front they stay level.
    "spread": 1.0,
}


def pose(base=None, **changes):
    p = dict(base or REST)
    p.update(changes)
    return p


def mix(a, b, t):
    """The pose t of the way from a to b."""
    out = {}
    for k, va in a.items():
        vb = b[k]
        if k == "eyes":
            out[k] = vb if t >= 0.5 else va
        elif isinstance(va, tuple):
            out[k] = tuple(x + (y - x) * t for x, y in zip(va, vb))
        else:
            out[k] = va + (vb - va) * t
    return out


def _v(*a):
    return np.array(a, dtype=float)


def yaw(v, deg):
    """Turns a (f, r, z) vector; positive brings the right side forward."""
    a = math.radians(deg)
    f, r, z = v
    return _v(f * math.cos(a) + r * math.sin(a), r * math.cos(a) - f * math.sin(a), z)


def _limb(root, goal, l1, l2, pole):
    """Two-bone joint: returns (middle joint, end). The end stops short if
    the goal is out of reach."""
    d = goal - root
    dist = max(1e-3, np.linalg.norm(d))
    u = d / dist
    dist = min(dist, (l1 + l2) * 0.995)
    end = root + u * dist
    a = (l1 * l1 - l2 * l2 + dist * dist) / (2 * dist)
    h = math.sqrt(max(0.0, l1 * l1 - a * a))
    side = pole - u * np.dot(pole, u)
    n = np.linalg.norm(side)
    side = side / n if n > 1e-3 else _v(1, 0, 0)
    return root + u * a + side * h, end


def solve(p):
    """Pose -> joints, all as (f, r, z)."""
    j = {}
    hip = _v(p["hip"][0], p["hip"][1], HIP_Z + p["hip"][2])
    lean, bend = math.radians(p["lean"]), math.radians(p["bend"])
    up = _v(math.sin(lean), math.sin(bend), math.cos(lean) * math.cos(bend))
    chest = hip + up * SPINE
    j["hip"], j["chest"], j["up"] = hip, chest, up
    j["waist"] = hip + up * 2.6
    j["neck"] = chest + up * 1.6
    j["head"] = chest + _v(up[0] * 4.4, up[1] * 4.4, 5.1) + _v(*p["head"])
    for s, sign in (("l", -1), ("r", 1)):
        hj = hip + yaw(_v(0, sign * HIP_W, -0.6), p["hipyaw"])
        fx, fr, fz, pitch = p[s + "f"]
        ankle = _v(fx, fr, fz + ANKLE)
        knee, ankle = _limb(hj, ankle, THIGH, SHIN, _v(1, sign * 0.22, 0.1))
        a = math.radians(pitch)
        toe = ankle + _v(TOE * math.cos(a), sign * 0.6, TOE * math.sin(a) - 0.2)
        j[s + "hip"], j[s + "knee"], j[s + "ankle"], j[s + "toe"] = hj, knee, ankle, toe
        sh = chest + yaw(_v(0, sign * SHOULDER_W, -0.9), p["twist"])
        elbow, hand = _limb(sh, chest + _v(*p[s + "h"]), UPPER_ARM, FOREARM,
                            _v(-0.8, sign * 0.3, -0.7))
        j[s + "sh"], j[s + "elbow"], j[s + "hand"] = sh, elbow, hand
    return j


class View:
    """The camera for one heading. 0 = toward the viewer, 90 = screen right."""

    def __init__(self, deg):
        a = math.radians(deg)
        self.h = (math.sin(a), math.cos(a))

    def __call__(self, v):
        f, r, z = v
        hx, hy = self.h
        gx, gy = f * hx - r * hy, f * hy + r * hx
        # x, y on screen, and how close to the viewer it is.
        return _v(FW / 2 + gx, GROUND + gy * TILT - z, gy * 0.84 + z * 0.45)


_yy, _xx = np.mgrid[0:FH * SS, 0:FW * SS]
_PX, _PY = (_xx + 0.5) / SS, (_yy + 0.5) / SS
_LIGHT = np.array((-0.5, -0.68, 0.54))


class Raster:
    def __init__(self):
        s = (FH * SS, FW * SS)
        self.depth = np.full(s, -1e9)
        self.part = np.full(s, -1, dtype=int)
        self.mat = np.zeros(s, dtype=int)
        self.shade = np.zeros(s)
        self.n = 0

    def limb(self, a, b, ra, rb, mat, part=None, lit=0.0, nearer=0.0):
        """A rounded limb from a to b (screen points) with a radius at each end.
        nearer lifts it toward the viewer, for clothes lying over a limb."""
        if part is None:
            part = self.n
            self.n += 1
        x0 = max(0, int((min(a[0] - ra, b[0] - rb)) * SS) - 1)
        x1 = int((max(a[0] + ra, b[0] + rb)) * SS) + 2
        y0 = max(0, int((min(a[1] - ra, b[1] - rb)) * SS) - 1)
        y1 = int((max(a[1] + ra, b[1] + rb)) * SS) + 2
        box = (slice(y0, y1), slice(x0, x1))
        px, py = _PX[box], _PY[box]
        dx, dy = b[0] - a[0], b[1] - a[1]
        ll = dx * dx + dy * dy
        t = np.clip(((px - a[0]) * dx + (py - a[1]) * dy) / ll, 0, 1) if ll > 1e-6 else np.zeros_like(px)
        r = ra + (rb - ra) * t
        ox, oy = px - (a[0] + dx * t), py - (a[1] + dy * t)
        h2 = r * r - ox * ox - oy * oy
        h = np.sqrt(np.maximum(h2, 0))
        z = a[2] + (b[2] - a[2]) * t + h + nearer
        win = (h2 > 0) & (z > self.depth[box])
        d = (ox * _LIGHT[0] + oy * _LIGHT[1] + h * _LIGHT[2]) / r + lit
        self.depth[box][win] = z[win]
        self.part[box][win] = part
        self.mat[box][win] = MATS.index(mat)
        self.shade[box][win] = d[win]
        return part

    def band(self, part, at, up, half, mat):
        """Recolours a strip across a part, e.g. a belt around the waist.
        at = a screen point on it, up = the way across the strip."""
        n = math.hypot(up[0], up[1])
        if n < 0.2:
            return
        across = ((_PX - at[0]) * up[0] + (_PY - at[1]) * up[1]) / n
        self.mat[(self.part == part) & (np.abs(across) < half)] = MATS.index(mat)

    def drape(self, part):
        """Shades a part as one smooth round form, lit from the left, so
        cloth over several limbs doesn't look lumpy."""
        on = self.part == part
        for y in np.nonzero(on.any(axis=1))[0]:
            xs = np.nonzero(on[y])[0]
            half = max(1.0, (xs[-1] - xs[0]) / 2)
            u = (xs - (xs[0] + xs[-1]) / 2) / half
            self.shade[y, xs] = 0.12 - 0.5 * u + 0.6 * np.sqrt(np.maximum(0, 1 - u * u))

    def reduce(self):
        """4x picture -> one colour per pixel. Each pixel takes the limb that
        covers most of it, so edges stay crisp with no blur."""
        def cells(a):
            return a.reshape(FH, SS, FW, SS).transpose(0, 2, 1, 3).reshape(FH, FW, SS * SS)
        part, mat, shade, depth = map(cells, (self.part, self.mat, self.shade, self.depth))
        levels = np.zeros((FH, FW), dtype=int)
        mats = np.zeros((FH, FW), dtype=int)
        zbuf = np.full((FH, FW), -1e9)
        parts = np.full((FH, FW), -1)
        for y, x in zip(*np.nonzero((part >= 0).sum(axis=2) >= SS * SS * 0.5)):
            seen = part[y, x][part[y, x] >= 0]
            p = np.bincount(seen).argmax()
            on = part[y, x] == p
            s = shade[y, x][on].mean()
            levels[y, x] = 0 if s < 0.05 else 1 if s < 0.42 else 2 if s < 0.8 else 3
            mats[y, x] = np.bincount(mat[y, x][on]).argmax()
            zbuf[y, x], parts[y, x] = depth[y, x][on].mean(), p
        img = canvas(FW, FH)
        steps = ((0, 1), (0, -1), (1, 0), (-1, 0))
        for y, x in zip(*np.nonzero(parts >= 0)):
            # A lone lighter or darker pixel is noise: it joins its neighbours.
            near = [levels[y + dy, x + dx] for dy, dx in steps
                    if parts[y + dy, x + dx] == parts[y, x] and mats[y + dy, x + dx] == mats[y, x]]
            level = levels[y, x]
            if near and level not in near:
                level = max(near, key=near.count)
            img[y, x] = RAMP_RGBA[mats[y, x], level]
        # Where one limb passes in front of another, the one behind gets a
        # dark edge so arms and legs stay readable against the body.
        edge = np.zeros((FH, FW), dtype=bool)
        for dy, dx in steps:
            q, z = np.roll(parts, (dy, dx), (0, 1)), np.roll(zbuf, (dy, dx), (0, 1))
            edge |= (parts >= 0) & (q >= 0) & (q != parts) & (z > zbuf + 1.5)
        for y, x in zip(*np.nonzero(edge)):
            img[y, x] = darker(tuple(int(v) for v in img[y, x]), 0.72)
        return img, zbuf


def tidy(img):
    """Removes lone pixels sticking out of the silhouette."""
    solid = (img[:, :, 3] > 0).astype(int)
    near = sum(np.roll(solid, d, (0, 1)) for d in ((0, 1), (0, -1), (1, 0), (-1, 0)))
    img[(solid == 1) & (near <= 1)] = 0
    return img


def outline(img):
    """One dark pixel around the silhouette, tinted by what it touches."""
    out = img.copy()
    solid = img[:, :, 3] > 0
    ink = np.array(PAL["ink"][:3], dtype=int)
    for dy, dx in ((1, 0), (0, -1), (0, 1), (-1, 0)):
        near = np.roll(solid, (dy, dx), (0, 1))
        src = np.roll(img, (dy, dx), (0, 1))
        for y, x in zip(*np.nonzero(near & ~solid & (out[:, :, 3] == 0))):
            c = np.array(darker(tuple(int(v) for v in src[y, x]), 0.35)[:3])
            out[y, x] = (*((c + ink) // 2), 255)
    return out


def render(p, deg, heads):
    """Draws a pose seen from `deg`. heads(deg, eyes) gives the head picture.
    Returns the frame and where the two hands are, from the feet."""
    apart = p["spread"] * abs(math.sin(math.radians(deg)))
    lf, rf = p["lf"], p["rf"]
    j = solve(pose(p, lf=(lf[0] + apart, *lf[1:]), rf=(rf[0] - apart, *rf[1:])))
    view = View(deg)
    s = {k: view(v) for k, v in j.items() if k != "up"}
    ras = Raster()
    sway_f, sway_z = p["sway"]

    for side in "lr":
        ras.limb(s[side + "hip"], s[side + "knee"], 1.9, 1.5, "pants", part=ras.n, lit=0.22)
        ras.limb(s[side + "knee"], s[side + "ankle"], 1.5, 1.15, "pants", part=ras.n, lit=0.22)
        ras.n += 1
        shin_mid = j[side + "knee"] * 0.35 + j[side + "ankle"] * 0.65
        ras.limb(view(shin_mid), s[side + "ankle"], 1.45, 1.25, "boot", part=ras.n)
        ras.limb(s[side + "ankle"], s[side + "toe"], 1.3, 1.15, "boot", part=ras.n)
        ras.n += 1

    # Torso: broad shoulders, narrower waist, and the hem of the tunic.
    t = ras.n
    ras.n += 1
    chest_l = j["lsh"] * 0.8 + j["rsh"] * 0.2 - j["up"] * 0.9
    chest_r = j["rsh"] * 0.8 + j["lsh"] * 0.2 - j["up"] * 0.9
    ras.limb(view(chest_l), view(chest_r), 2.1, 2.1, "tunic", t)
    # Depth of the ribcage, and shoulders that slope down from the neck.
    ribs = (chest_l + chest_r) / 2 - j["up"] * 1.2
    ras.limb(view(ribs - _v(1.1, 0, 0)), view(ribs + _v(1.4, 0, 0)), 2.5, 2.4, "tunic", t)
    ras.limb(view(j["waist"] - _v(0.8, 0, 0)), view(j["waist"] + _v(0.8, 0, 0)), 2.3, 2.3, "tunic", t)
    for side in "lr":
        ras.limb(view(j["chest"] + j["up"] * 0.6), s[side + "sh"], 1.2, 1.2, "tunic", t)
    for a in (chest_l, chest_r):
        ras.limb(view(a), s["waist"], 2.3, 2.1, "tunic", t)
    hem = -j["up"] * 1.9 + _v(-0.1 * abs(sway_f), 0, 0)
    for side in "lr":
        ras.limb(s["waist"], view(j[side + "hip"] + hem), 2.2, 2.35, "tunic", t, nearer=1.2)
    ras.drape(t)
    belt = j["waist"] - j["up"] * 1.4
    ras.band(t, view(belt), view(belt + j["up"]) - view(belt), 0.8, "belt")
    # The loose end of the belt swings behind the movement.
    knot = belt + yaw(_v(1.6, -1.9, -0.4), p["hipyaw"])
    ras.limb(view(knot), view(knot + _v(0.3 + sway_f, -0.4, -4.2 + sway_z)), 0.75, 0.6, "belt")

    ras.limb(s["neck"] - _v(0, -1, 0), s["neck"], 1.3, 1.3, "skin", lit=-0.35)
    for side in "lr":
        ras.limb(s[side + "sh"], s[side + "elbow"], 1.55, 1.35, "sleeve", part=ras.n, nearer=0.8)
        ras.n += 1
        ras.limb(s[side + "elbow"], s[side + "hand"], 1.15, 1.0, "skin", part=ras.n, nearer=0.8)
        # A hand thrust at the viewer looks a little bigger.
        big = 1.25 + min(0.5, max(0.0, (s[side + "hand"][2] - s[side + "sh"][2]) * 0.07))
        ras.limb(s[side + "hand"], s[side + "hand"], big, big, "skin", part=ras.n, lit=0.1, nearer=0.8)
        ras.n += 1

    img, zbuf = ras.reduce()
    # The head is a hand-made picture, so the face stays clean.
    pic, (ax, ay) = heads(deg, p["eyes"])
    hx, hy = int(round(s["head"][0] - ax)), int(round(s["head"][1] - ay))
    for y in range(pic.shape[0]):
        for x in range(pic.shape[1]):
            if pic[y, x, 3] and zbuf[hy + y, hx + x] < s["head"][2] + 1.5:
                img[hy + y, hx + x] = pic[y, x]
    hands = [(round(float(s[k][0] - FW / 2), 1), round(float(s[k][1] - GROUND), 1))
             for k in ("lhand", "rhand")]
    return outline(tidy(img)), hands
