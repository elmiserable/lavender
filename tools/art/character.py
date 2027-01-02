"""The player character: his face, his poses and his animations.

rig.py turns poses into pictures. This file holds what is particular to him:
the head, drawn by hand for each direction, and the poses that make up every
animation. It writes two files that belong together:
  art/player.png             one row per direction, one column per frame
  scripts/player_frames.gd   which columns belong to which animation, how
                             long frames last, and where the hands are
Rows: 0 = down, 1 = down-right, 2 = right, 3 = up-right, 4 = up. The game
mirrors 1..3 for the left side."""

import math
import os

import numpy as np

from pixel import PAL, canvas, from_ascii, save
from rig import (ANKLE, FH, FOREARM, FW, GROUND, HIP_Z, REST, SHIN, SHOULDER_W, THIGH, TOE,
                 UPPER_ARM, mix, pose, render, yaw)

ANGLES = (0, 45, 90, 135, 180)

# Brown hair, teal tunic: nothing lavender on him, that colour is the Hush.
KEYS = {
    "h": PAL["k0"], "H": PAL["k1"], "k": PAL["k2"], "K": PAL["k3"],
    "S": PAL["sk2"], "s": PAL["sk1"], "L": PAL["sk3"], "d": PAL["sk0"],
    "E": PAL["ink"], "c": PAL["sk1"],
}
# E = open eye, c = the lid when the eye is closed.
HEADS = {
    0: [
        "..kkHk..",
        ".kKKkkH.",
        "HKkkkHkH",
        "HkHkHHkh",
        "HSHSSHSh",
        "hSESSESh",
        ".SLSSSs.",
        "..sSSs..",
    ],
    45: [
        "..kkHk..",
        ".kKKkkH.",
        "HKkkkkHk",
        "HkkHkHkH",
        "hHkHSSHS",
        "hHSESSES",
        ".hsSSLSS",
        "...sSSs.",
    ],
    90: [
        "..kkkH..",
        ".kKKkkkH",
        "HKkkkHkH",
        "HkkHkkHk",
        "hHkHHSSH",
        "hHHSSSE.",
        ".hHsSLSS",
        "...sSSs.",
    ],
    135: [
        "..kkkH..",
        ".kKKkkH.",
        "HKkkkkkH",
        "HkkHkkHk",
        "HkHkkHkH",
        "hHkHkHsS",
        ".hHhHHs.",
        "..hHsh..",
    ],
    180: [
        "..kkkH..",
        ".kKKkkH.",
        "HKkHkkkH",
        "HkkkHkHk",
        "HHkHkkHH",
        "hHkHkHHh",
        ".hHhHHh.",
        "..hHHh..",
    ],
}


def head(deg, eyes):
    rows = HEADS[deg]
    if not eyes:
        rows = [r.replace("E", "c") for r in rows]
    return from_ascii(rows, KEYS), (3.5, 4.0)


# --- Moving -----------------------------------------------------------------

# Both walks are built from joint angles, the way people really move: how far
# each joint is bent at each moment of a step (percent of the cycle, starting
# when that foot lands, in degrees). The body's height then follows from the
# leg that is standing on the ground.
#   hip:  thigh forward (+) or back (-)     knee: how far it is bent
#   foot: toes up (+) or down (-)
WALK = {
    "hip": {0: 22, 12: 18, 30: 4, 50: -11, 60: -6, 72: 11, 86: 23},
    "knee": {0: 4, 12: 14, 30: 5, 45: 6, 60: 36, 72: 56, 86: 24, 95: 4},
    "foot": {0: 10, 8: 1, 20: 0, 38: 0, 50: -18, 61: -48, 74: -22, 88: 10},
    "stance": 0.60,
    "lean": 1, "twist": 4, "hipyaw": 4,
    "arm": (-6, 15), "elbow": (11, 4),  # angle in the middle of the swing, and how much it varies
}
# Normal movement, matched to the SpriteCook test walk that Maziar picked: feet
# low, short even steps, and arms that hang a little back and swing wide.
STRIDE = {
    "hip": {0: 22, 12: 18, 30: 4, 48: -13, 58: -8, 72: 17, 86: 22},
    "knee": {0: 3, 12: 13, 30: 5, 44: 6, 58: 34, 71: 50, 86: 23, 95: 3},
    "foot": {0: 7, 8: 1, 20: 0, 36: 0, 48: -6, 59: -22, 73: -11, 88: 5},
    "stance": 0.57,
    "lean": 1, "twist": 5, "hipyaw": 4,
    "arm": (-7, 22), "elbow": (12, 6),
}

# Running: the knee folds under him as the leg swings through, and for a
# moment both feet are off the ground. "hop" = how high he rises then. Upright
# and loose: leaning far forward with low hips looked sneaky.
RUN = {
    "hip": {0: 25, 12: 22, 26: 3, 38: -19, 47: -22, 60: 6, 74: 40, 86: 42},
    "knee": {0: 10, 13: 36, 26: 30, 38: 12, 50: 52, 63: 96, 76: 86, 89: 34},
    "foot": {0: 5, 8: 0, 24: 0, 38: -30, 50: -52, 64: -40, 80: -8, 92: 6},
    "stance": 0.37, "hop": 1.0,
    "lean": 7, "twist": 10, "hipyaw": 6,
    "arm": (-16, 32), "elbow": (94, 16),
}


def _curve(points, phase):
    """Reads a joint curve at a phase (0 to 1), smoothly and looping."""
    xs, ys = list(points), list(points.values())
    near = [np.interp((phase + d) * 100 % 100, xs, ys, period=100) for d in (-0.04, -0.02, 0, 0.02, 0.04)]
    return float(np.dot(near, (1, 2, 3, 2, 1)) / 9)


def _leg(gait, phase):
    """Ankle position from the hip joint (forward, up), toe pitch, and how
    far the sole is below the hip."""
    hip = math.radians(_curve(gait["hip"], phase))
    shin = hip - math.radians(_curve(gait["knee"], phase))
    pitch = _curve(gait["foot"], phase)
    f = THIGH * math.sin(hip) + SHIN * math.sin(shin)
    z = -THIGH * math.cos(hip) - SHIN * math.cos(shin)
    toe = TOE * math.sin(math.radians(pitch))
    return f, z, pitch, -min(z, z + toe) + ANKLE


def _height(gait, p):
    """Hip height: held up by whichever foot is on the ground."""
    q, stance = p % 0.5, gait["stance"]
    if stance < q:
        # Both feet in the air: from where one pushed off to where the other lands.
        t = (q - stance) / (0.5 - stance)
        off, land = _leg(gait, stance)[3], _leg(gait, 0.0)[3]
        return off + (land - off) * t + gait["hop"] * 4 * t * (1 - t)
    return max(_leg(gait, r)[3] for r in (q, q + 0.5) if r <= stance)


def _arm(gait, swing, sign):
    """Hand position from the chest. swing: 1 = this arm fully forward."""
    mid, size = gait["arm"]
    bend, more = gait["elbow"]
    upper = math.radians(mid + size * swing)
    fore = upper + math.radians(bend + more * swing)
    f, r, z = yaw((0, sign * SHOULDER_W, -0.9), gait["twist"] * swing * sign)
    return (f + UPPER_ARM * math.sin(upper) + FOREARM * math.sin(fore), r + sign * 0.7,
            z - UPPER_ARM * math.cos(upper) - FOREARM * math.cos(fore))


def _step(gait, i, n):
    p = i / n
    s = math.cos(2 * math.pi * (p - 0.03))  # +1: left leg forward, so right arm forward
    h = _height(gait, p)
    feet = {}
    for side, sign, q in (("lf", -1, p), ("rf", 1, p + 0.5)):
        f, z, pitch, _ = _leg(gait, q)
        feet[side] = (f, sign * 1.8, h + z - ANKLE, pitch)
    return pose(hip=(0, 0, h - HIP_Z + 0.6), lean=gait["lean"], twist=gait["twist"] * s,
                hipyaw=-gait["hipyaw"] * s, spread=0, lh=_arm(gait, -s, -1), rh=_arm(gait, s, 1),
                sway=(-0.4 * gait["lean"] - 0.5, 0.3), **feet)


def _ground(gait):
    """Pixels covered in one cycle if the standing foot doesn't slide."""
    return (_leg(gait, 0.04)[0] - _leg(gait, gait["stance"] - 0.04)[0]) / (gait["stance"] - 0.08)


GAIT_FRAMES = 12
# At full speed the feet may glide this much, which looks calmer than
# shuffling faster to keep up. Running covers ground in the air as well.
STRIDE_GLIDE = 1.47
RUN_GLIDE = 1.6


def walk(i):
    return _step(WALK, i, GAIT_FRAMES)


def stride(i):
    return _step(STRIDE, i, GAIT_FRAMES)


def run(i):
    return _step(RUN, i, GAIT_FRAMES)


def idle(i, n=6):
    """Standing at ease. Only the chest, shoulders and head move with the
    breath; the legs stay put."""
    b = 0.5 - 0.5 * math.cos(2 * math.pi * i / n)
    return pose(lh=(0.5, -4.5, -11.4 + 0.4 * b), rh=(0.3, 4.5, -11.4 + 0.4 * b),
                head=(0, 0, 0.8 * b), lean=0.5 - b)


# --- Fighting ---------------------------------------------------------------
# Side-on stance, left foot forward, weight low, open guard.

GUARD = pose(hip=(0, 0, -2.4), lean=7, twist=-22, hipyaw=-20,
             lf=(4.6, -2.4, 0, 0), rf=(-4.6, 2.9, 0, 0),
             lh=(6.6, -2.2, -1.6), rh=(3.4, 2.6, -4.6))


def guard(i, n=4):
    b = math.sin(2 * math.pi * i / n)
    return pose(GUARD, hip=(0, 0, -2.4 + 0.45 * b), lh=(6.6, -2.2, -1.6 + 0.4 * b),
                rh=(3.4, 2.6, -4.6 + 0.4 * b), sway=(0.4 * b, 0))


# Right palm: hips and shoulders whip round, back heel lifts.
PALM_WIND = pose(GUARD, hip=(-0.6, 0, -2.8), lean=2, twist=-42, hipyaw=-30,
                 lh=(7, -1.5, -2), rh=(-2.4, 5, -4.2), sway=(1, 0))
PALM_HIT = pose(GUARD, hip=(3.2, 0, -3.8), lean=17, twist=46, hipyaw=30,
                lf=(7.6, -2.2, 0, 0), rf=(-6.4, 2.4, 1.0, -30),
                lh=(-1.4, -4.6, -4.4), rh=(13, 1.0, -0.8), sway=(-3.4, 1.6))
# Left palm: steps through onto the right foot.
BACK_WIND = pose(GUARD, hip=(0, 0, -2.8), lean=5, twist=40, hipyaw=24,
                 lf=(2, -2.4, 0, 0), rf=(-2, 2.6, 0.8, -12),
                 lh=(-2.4, -5, -4), rh=(7, 1.5, -2), sway=(1, 0))
BACK_HIT = pose(GUARD, hip=(3.2, 0, -3.8), lean=17, twist=-46, hipyaw=-30,
                lf=(-6.4, -2.4, 1.0, -30), rf=(7.6, 2.2, 0, 0),
                lh=(13, -1.0, -0.8), rh=(-1.4, 4.6, -4.4), sway=(-3.4, 1.6))
# Finisher: both palms from the hip, deep lunge.
BURST_WIND = pose(GUARD, hip=(-1.6, 0, -4.4), lean=-3, twist=-30, hipyaw=-20,
                  lf=(4.4, -2.8, 0, 0), rf=(-4, 3.2, 0, 0),
                  lh=(-0.5, 2.0, -6.2), rh=(-2.5, 5, -6.6), sway=(1.5, 0))
BURST_HIT = pose(GUARD, hip=(4.2, 0, -5.4), lean=24, twist=0, hipyaw=0,
                 lf=(9, -2.6, 0, 0), rf=(-7.4, 3, 1.0, -30),
                 lh=(10.6, -3, 0.6), rh=(10.6, 3, -0.8), sway=(-4.4, 2.6))
# Slam: up on the toes, then a fist driven into the ground.
SLAM_WIND = pose(hip=(0, 0, 0.6), lean=-9, twist=-24, hipyaw=-10,
                 lf=(2.4, -2.8, 1.6, -30), rf=(-2, 2.8, 1.2, -32),
                 lh=(3.4, -6.4, 4), rh=(-0.6, 6, 9), sway=(0.6, 1.4))
SLAM_HIT = pose(hip=(-0.6, 0, -8.6), lean=44, twist=26, hipyaw=6,
                lf=(5.6, -4, 0, 0), rf=(-6.2, 3.8, 1.4, -38),
                lh=(0.4, -8.2, -5.4), rh=(4.6, 1.6, -10.4), head=(0.5, 0, -0.4), sway=(-2, 4.6))
# Lifting by mind: sink and scoop, haul both hands up, then fling forward.
LIFT_WIND = pose(hip=(0, 0, -4.8), lean=16, twist=0, hipyaw=0,
                 lf=(3, -4, 0, 0), rf=(-2.6, 4, 0, 0),
                 lh=(4.4, -5.8, -7.6), rh=(4.4, 5.8, -7.6), sway=(0.5, 0))
LIFT_UP = pose(hip=(-0.6, 0, -1.4), lean=-8, twist=0, hipyaw=0,
               lf=(3.4, -3.8, 0, 0), rf=(-3, 3.8, 0, 0),
               lh=(4, -8, 7.2), rh=(4, 8, 7.2), head=(-0.5, 0, 0.3), sway=(1.4, 1.4))
LIFT_THROW = pose(hip=(3, 0, -3.8), lean=20, twist=16, hipyaw=8,
                  lf=(7.4, -3, 0, 0), rf=(-5.8, 3, 1.0, -28),
                  lh=(8.6, -3.8, -0.4), rh=(11.4, 1.8, 1.2), sway=(-3.6, 2))


def _settle(p, t):
    """On the way from a finished move back to the guard."""
    return mix(p, GUARD, t)


def _push(p, f):
    """The same pose carried a little further, so a held hit never freezes."""
    h = p["hip"]
    return pose(p, hip=(h[0] + f, h[1], h[2] - f * 0.4), sway=(p["sway"][0] * 0.45, p["sway"][1] * 0.3))


# --- Dashing and stopping ---------------------------------------------------

DASH = pose(hip=(2, 0, -5.4), lean=52, twist=14, hipyaw=6,
            lf=(6.6, -1.8, 1.2, 8), rf=(-10.4, 1.8, 3.4, -58),
            lh=(-6.4, -4.4, -2), rh=(-5.2, 4.6, -3.4), head=(-0.8, 0, -0.2), sway=(-5.4, 4))
DASH_IN = mix(stride(0), DASH, 0.6)
SKID = pose(hip=(-2.6, 0, -3.8), lean=-9, twist=-14, hipyaw=-14,
            lf=(5.6, -2.6, 0, 14), rf=(-2.6, 3, 0, 0),
            lh=(4.6, -6.4, -4.4), rh=(-1.4, 7, -5), sway=(3, 1.8))
STOP = pose(hip=(-0.5, 0, -0.7), lean=-2, twist=-4, hipyaw=-5,
            lf=(2.6, -2.4, 0, 0), rf=(-1.2, 2.4, 0, 0),
            lh=(1.6, -4.9, -10.4), rh=(0.2, 4.9, -10.4), sway=(1.4, 0.3))

# name: (frames, seconds each frame lasts, loops). Hits land on the button
# press, so each strike has one short wind-up frame and is out on the second.
ANIMS = {
    "idle": ([idle(i) for i in range(6)], [0.45] * 6, True),
    "blink": ([pose(idle(i), eyes=0) for i in range(6)], [0.45] * 6, True),
    "walk": ([walk(i) for i in range(GAIT_FRAMES)], [0.05] * GAIT_FRAMES, True),
    "stride": ([stride(i) for i in range(GAIT_FRAMES)], [0.04] * GAIT_FRAMES, True),
    "run": ([run(i) for i in range(GAIT_FRAMES)], [0.035] * GAIT_FRAMES, True),
    "dash": ([DASH_IN, DASH, _push(DASH, 0.8)], [0.03, 0.06, 0.06], False),
    "skid": ([SKID, mix(SKID, STOP, 0.6), mix(STOP, REST, 0.5)], [0.08, 0.06, 0.06], False),
    "guard": ([guard(i) for i in range(4)], [0.18] * 4, True),
    "strike_a": ([PALM_WIND, PALM_HIT, _push(PALM_HIT, 0.7), _settle(PALM_HIT, 0.45), _settle(PALM_HIT, 0.85)],
                 [0.03, 0.07, 0.06, 0.05, 0.05], False),
    "strike_b": ([BACK_WIND, BACK_HIT, _push(BACK_HIT, 0.7), _settle(BACK_HIT, 0.45), _settle(BACK_HIT, 0.85)],
                 [0.03, 0.07, 0.06, 0.05, 0.05], False),
    "burst": ([BURST_WIND, BURST_HIT, _push(BURST_HIT, 0.9), _push(BURST_HIT, 0.4), _settle(BURST_HIT, 0.45),
               _settle(BURST_HIT, 0.85)], [0.03, 0.07, 0.08, 0.07, 0.06, 0.06], False),
    "slam": ([SLAM_WIND, SLAM_HIT, _push(SLAM_HIT, 0.6), SLAM_HIT, _settle(SLAM_HIT, 0.4),
              _settle(SLAM_HIT, 0.8)], [0.03, 0.07, 0.1, 0.08, 0.06, 0.06], False),
    "raise": ([LIFT_WIND, LIFT_UP, _push(LIFT_UP, -0.4), LIFT_THROW, _push(LIFT_THROW, 0.7),
               _settle(LIFT_THROW, 0.5), _settle(LIFT_THROW, 0.85)],
              [0.03, 0.06, 0.05, 0.07, 0.06, 0.05, 0.05], False),
}

SCRIPT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "scripts", "player_frames.gd")


def _write_table(cols, hands):
    lines = [
        "class_name PlayerFrames",
        "extends RefCounted",
        "## Made by tools/art/character.py together with art/player.png. Don't edit",
        "## by hand: change the poses there and run tools/art/build_all.py.",
        "",
        f"const COLS := {cols}",
        f"const ROWS := {len(ANGLES)}",
        f"const SIZE := Vector2i({FW}, {FH})",
        "## Row of the ground line inside a frame.",
        f"const GROUND := {GROUND}",
        "## Pixels travelled in one full cycle (two steps).",
        f"const WALK_CYCLE := {_ground(WALK):.1f}",
        f"const STRIDE_CYCLE := {_ground(STRIDE) * STRIDE_GLIDE:.1f}",
        f"const RUN_CYCLE := {_ground(RUN) * RUN_GLIDE:.1f}",
        "",
        "## first = first column, times = seconds each frame lasts.",
        "const ANIMS := {",
    ]
    col = 0
    for name, (frames, times, loop) in ANIMS.items():
        lines.append(f'\t"{name}": {{"first": {col}, "times": {times}, "loop": {str(loop).lower()}}},')
        col += len(frames)
    lines += ["}", "", "## Where the hands are, from the feet: [row][column] = left x, y, right x, y.",
              "const HANDS := ["]
    for row in hands:
        flat = ", ".join(f"[{l[0]}, {l[1]}, {r[0]}, {r[1]}]" for l, r in row)
        lines.append(f"\t[{flat}],")
    lines += ["]", ""]
    with open(SCRIPT, "w") as fh:
        fh.write("\n".join(lines))


def build(out_dir):
    poses = [p for frames, times, _ in ANIMS.values() for p, _t in zip(frames, times, strict=True)]
    sheet = canvas(FW * len(poses), FH * len(ANGLES))
    hands = []
    for row, deg in enumerate(ANGLES):
        hands.append([])
        for col, p in enumerate(poses):
            img, h = render(p, deg, head)
            sheet[row * FH:(row + 1) * FH, col * FW:(col + 1) * FW] = img
            hands[-1].append(h)
    save(sheet, f"{out_dir}/player.png")
    _write_table(len(poses), hands)
