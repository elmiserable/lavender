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

from pixel import PAL, canvas, from_ascii, save
from rig import FH, FW, GROUND, REST, mix, pose, render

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

def _foot(phase, reach, duty, lift, r, roll):
    """Where a foot is in its step. It stays planted for `duty` of the cycle,
    sliding back at exactly walking speed, then swings through the air.
    roll = how far the heel comes up behind (degrees); a lot looks like
    tiptoeing at walking speed."""
    phase %= 1.0
    if phase < duty:
        t = phase / duty
        off = max(0, (t - 0.72) / 0.28)
        return (reach * (1 - 2 * t), r, roll * 0.04 * off, 16 * max(0, 1 - t * 4) - roll * 0.85 * off)
    t = (phase - duty) / (1 - duty)
    ease = t * t * (3 - 2 * t)
    return (reach * (2 * ease - 1), r, lift * math.sin(math.pi * min(1, t * 0.9 + 0.1)) + roll * 0.03 * (1 - t),
            -roll * (1 - t) + 16 * t)


# How far a planted foot slides back (each way) and how much of the cycle it
# stays down. The game steps through the frames by distance walked, using
# WALK_CYCLE and RUN_CYCLE, so feet grip the ground at any speed.
WALK_REACH, WALK_DUTY = 5.8, 0.56
RUN_REACH, RUN_DUTY = 7.2, 0.38


def walk(i, n=8):
    """A stroll: back straight, legs nearly straight, arms hanging loose."""
    p = i / n
    s = math.cos(2 * math.pi * p)  # +1: left foot in front
    bob = -0.5 * math.cos(4 * math.pi * p)
    return pose(hip=(0, 0.4 * math.sin(2 * math.pi * p), bob - 0.1), lean=0, twist=6 * s, hipyaw=-5 * s,
                lf=_foot(p, WALK_REACH, WALK_DUTY, 1.2, -1.8, 24),
                rf=_foot(p + 0.5, WALK_REACH, WALK_DUTY, 1.2, 1.8, 24),
                lh=(0.6 - 3.2 * s, -4.9, -10.2 + 0.4 * abs(s)), rh=(0.6 + 3.2 * s, 4.9, -10.2 + 0.4 * abs(s)),
                sway=(-0.7 - 0.5 * s, 0.2))


def run(i, n=8):
    """Normal movement: an easy, upright jog with loose arms."""
    p = i / n
    s = math.cos(2 * math.pi * (p - 0.04))
    # Lowest just after a foot lands, highest in the air between steps.
    bob = -0.9 * math.cos(4 * math.pi * (p - 0.13))
    return pose(hip=(0.2, 0, bob - 0.2), lean=3, twist=9 * s, hipyaw=-8 * s,
                lf=_foot(p, RUN_REACH, RUN_DUTY, 2.4, -1.6, 32),
                rf=_foot(p + 0.5, RUN_REACH, RUN_DUTY, 2.4, 1.6, 32),
                lh=(1.0 - 4.2 * s, -4.8, -9.4 + 1.0 * max(0, -s)),
                rh=(1.0 + 4.2 * s, 4.8, -9.4 + 1.0 * max(0, s)),
                sway=(-2 - 0.6 * math.cos(4 * math.pi * p), 0.8 + 0.7 * math.sin(4 * math.pi * p)))


def idle(i, n=6):
    b = math.sin(2 * math.pi * i / n)
    return pose(hip=(0, 0.25, -0.05 + 0.25 * b), lean=0.5 - 0.8 * b,
                lh=(0.7, -5.0 - 0.2 * b, -10.2 + 0.3 * b), rh=(0.4, 5.0 + 0.2 * b, -10.2 + 0.3 * b),
                head=(0, 0, 0.25 * b), sway=(0.35 * b, 0))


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
DASH_IN = mix(run(0), DASH, 0.6)
SKID = pose(hip=(-2.6, 0, -3.8), lean=-9, twist=-14, hipyaw=-14,
            lf=(5.6, -2.6, 0, 14), rf=(-2.6, 3, 0, 0),
            lh=(4.6, -6.4, -4.4), rh=(-1.4, 7, -5), sway=(3, 1.8))
STOP = pose(hip=(-0.5, 0, -0.7), lean=-2, twist=-4, hipyaw=-5,
            lf=(2.6, -2.4, 0, 0), rf=(-1.2, 2.4, 0, 0),
            lh=(1.6, -5.2, -9.8), rh=(0.2, 5.2, -9.8), sway=(1.4, 0.3))

# name: (frames, seconds each frame lasts, loops). Hits land on the button
# press, so each strike has one short wind-up frame and is out on the second.
ANIMS = {
    "idle": ([idle(i) for i in range(6)], [0.2] * 6, True),
    "blink": ([pose(idle(i), eyes=0) for i in range(6)], [0.2] * 6, True),
    "walk": ([walk(i) for i in range(8)], [0.08] * 8, True),
    "run": ([run(i) for i in range(8)], [0.07] * 8, True),
    "stop": ([STOP, mix(STOP, REST, 0.6)], [0.07, 0.07], False),
    "dash": ([DASH_IN, DASH, _push(DASH, 0.8)], [0.03, 0.06, 0.06], False),
    "skid": ([SKID, mix(SKID, STOP, 0.6), mix(STOP, REST, 0.5)], [0.08, 0.06, 0.06], False),
    "guard": ([guard(i) for i in range(4)], [0.18] * 4, True),
    "strike_a": ([PALM_WIND, PALM_HIT, _push(PALM_HIT, 0.7), _settle(PALM_HIT, 0.45), _settle(PALM_HIT, 0.85)],
                 [0.03, 0.08, 0.08, 0.06, 0.06], False),
    "strike_b": ([BACK_WIND, BACK_HIT, _push(BACK_HIT, 0.7), _settle(BACK_HIT, 0.45), _settle(BACK_HIT, 0.85)],
                 [0.03, 0.08, 0.08, 0.06, 0.06], False),
    "burst": ([BURST_WIND, BURST_HIT, _push(BURST_HIT, 0.9), _push(BURST_HIT, 0.4), _settle(BURST_HIT, 0.45),
               _settle(BURST_HIT, 0.85)], [0.04, 0.09, 0.1, 0.09, 0.07, 0.07], False),
    "slam": ([SLAM_WIND, SLAM_HIT, _push(SLAM_HIT, 0.6), SLAM_HIT, _settle(SLAM_HIT, 0.4),
              _settle(SLAM_HIT, 0.8)], [0.04, 0.09, 0.12, 0.1, 0.08, 0.08], False),
    "raise": ([LIFT_WIND, LIFT_UP, _push(LIFT_UP, -0.4), LIFT_THROW, _push(LIFT_THROW, 0.7),
               _settle(LIFT_THROW, 0.5), _settle(LIFT_THROW, 0.85)],
              [0.04, 0.07, 0.07, 0.08, 0.08, 0.06, 0.06], False),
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
        "## Pixels travelled in one full walk or run cycle (two steps).",
        f"const WALK_CYCLE := {2 * WALK_REACH / WALK_DUTY:.1f}",
        f"const RUN_CYCLE := {2 * RUN_REACH / RUN_DUTY:.1f}",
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
