"""The player character, 16x24 per frame, seen from the front-top (3/4 view).

Sheet layout (player.png): 9 columns x 3 rows.
  rows:    0 = facing down, 1 = facing up, 2 = facing right (left is mirrored)
  columns: 0 = idle, 1..4 = walk cycle,
           5..8 = martial arts poses: 5 = strike with the near hand,
           6 = strike with the other hand, 7 = both arms raised (lifting
           and throwing by mind), 8 = low crouch, fists to the ground (slam)
Heads and bodies are drawn from small text pictures; legs and arms are
placed by code so every walk frame stays consistent.
"""

from pixel import PAL, canvas, from_ascii, outline, paste, save

FW, FH = 16, 24

KEYS = {
    # Brown hair: nothing lavender on the player, that colour is the Hush.
    "H": PAL["k1"], "h": PAL["k0"], "k": PAL["k2"], "K": PAL["k3"],
    "S": PAL["sk2"], "s": PAL["sk1"], "L": PAL["sk3"],
    "E": PAL["ink"], "b": PAL["pink"],
    "T": PAL["teal2"], "t": PAL["teal1"], "U": PAL["teal3"], "D": PAL["teal0"],
    "B": PAL["k1"], "Y": PAL["yel0"],
}

HEAD_DOWN = [
    ".....hHHHHh.....",
    "....HHkKkHHh....",
    "...HHkKkHHHHh...",
    "...HkHHHHHHHh...",
    "...HHSHHHSHHh...",
    "...hSLLSSSSSh...",
    "...hSESSSSESh...",
    "...hSESSSSEsh...",
    "....sbSSSSbs....",
    ".....ssSSss.....",
]
HEAD_UP = [
    ".....hHHHHh.....",
    "....HHkKkHHh....",
    "...HHkKkHHHHh...",
    "...HkHHHHHHHh...",
    "...HkHHHHHHHh...",
    "...hHHHHHHHHh...",
    "...hHHHHHHHhh...",
    "...hhHHHHHHhh...",
    "....hhHHHHhh....",
    ".....sSSSSs.....",
]
HEAD_SIDE = [
    ".....hHHHHH.....",
    "....hHkKkHHH....",
    "...hHkKkHHHHH...",
    "...hHHHHHHHHHh..",
    "...hHHHHHHSHHh..",
    "...hHHHHSSLSS...",
    "...hHHHSSSSES...",
    "...hhHHsSSSESS..",
    "....hHHsSSSSs...",
    ".....hhssSSs....",
]
TORSO_DOWN = [
    "....UTTTTTTt....",
    "....UTTYTTTt....",
    "....UTTTTTTt....",
    "....UTTTTTTt....",
    "....BBBBBBBB....",
    "....TTTTTTTt....",
]
TORSO_UP = [
    "....TTTTTTTt....",
    "....UTTTTTTt....",
    "....UTTTTTTt....",
    "....UTTTTTTt....",
    "....BBBBBBBB....",
    "....TTTTTTTt....",
]
TORSO_SIDE = [
    ".....UTTTTt.....",
    ".....UTTTTt.....",
    ".....UTTTTt.....",
    ".....UTTTTt.....",
    ".....BBBBBB.....",
    ".....TTTTTt.....",
]


def _leg(img, x, top, lifted, dark=False):
    """3px wide leg: trousers then a boot. lifted = drawn 1px higher."""
    y0 = top - (1 if lifted else 0)
    pants = PAL["k1"] if not dark else PAL["k0"]
    boot = PAL["k3"] if not dark else PAL["k2"]
    for y in range(y0, y0 + 3):
        for i in range(3):
            img[y, x + i] = pants if i < 2 else PAL["k0"]
    for y in range(y0 + 3, y0 + 5):
        for i in range(3):
            img[y, x + i] = boot if (y == y0 + 3 and i < 2) else (PAL["k2"] if not dark else PAL["k1"])


def _arm(img, x, top, drop, skin_side=False):
    """Sleeve with a hand at the end. drop moves the hand down (swing)."""
    for y in range(top, top + 4 + drop):
        img[y, x] = PAL["teal0"] if not skin_side else PAL["teal1"]
    img[top + 4 + drop, x] = PAL["sk1"] if not skin_side else PAL["sk2"]


def frame(direction, step):
    img = canvas(FW, FH)
    # step: 0 idle, 1 left foot up, 2 pass, 3 right foot up, 4 pass
    bob = 1 if step in (2, 4) else 0
    leg_top = 18
    if direction in ("down", "up"):
        _leg(img, 5, leg_top, step == 1)
        _leg(img, 8, leg_top, step == 3)
        torso = TORSO_DOWN if direction == "down" else TORSO_UP
        head = HEAD_DOWN if direction == "down" else HEAD_UP
        swing_l = {0: 0, 1: -1, 2: 0, 3: 1, 4: 0}[step]
        _arm(img, 3, 13 + bob, max(0, swing_l), skin_side=True)
        _arm(img, 12, 13 + bob, max(0, -swing_l))
        paste(img, from_ascii(torso, KEYS), 0, 12 + bob)
        paste(img, from_ascii(head, KEYS), 0, 2 + bob)
    else:
        stride = {0: 0, 1: 2, 2: 0, 3: -2, 4: 0}[step]
        _leg(img, 6 - stride // 2, leg_top, step == 3, dark=True)   # far leg
        _leg(img, 7 + stride // 2, leg_top, step == 1)            # near leg
        paste(img, from_ascii(TORSO_SIDE, KEYS), 0, 12 + bob)
        paste(img, from_ascii(HEAD_SIDE, KEYS), 0, 2 + bob)
        # Near arm swings opposite the near leg.
        ax = 7 - stride // 2
        for y in range(13 + bob, 17 + bob):
            img[y, ax] = PAL["teal1"]
            img[y, ax + 1] = PAL["teal2"]
        img[17 + bob, ax] = PAL["sk1"]
        img[17 + bob, ax + 1] = PAL["sk2"]
    return outline(img)


POSES = ("strike_a", "strike_b", "raise", "slam")


def _px(img, x, y, c):
    if 0 <= x < FW and 0 <= y < FH:
        img[y, x] = c


def _sleeve(img, pts, near=True):
    """A 1px arm along a list of points, ending in a hand."""
    for (x, y) in pts[:-1]:
        _px(img, x, y, PAL["teal1"] if near else PAL["teal0"])
    x, y = pts[-1]
    _px(img, x, y, PAL["sk2"] if near else PAL["sk1"])


def _line(x0, y0, x1, y1):
    n = max(abs(x1 - x0), abs(y1 - y0))
    return [(round(x0 + (x1 - x0) * i / n), round(y0 + (y1 - y0) * i / n)) for i in range(n + 1)]


def _fist(img, x, y, near=True):
    """A 2x2 fist with its own dark rim, so it reads even over the body."""
    for dx in range(-1, 3):
        for dy in range(-1, 3):
            if dx in (-1, 2) or dy in (-1, 2):
                if not (dx in (-1, 2) and dy in (-1, 2)):
                    _px(img, x + dx, y + dy, PAL["ink"])
    for dx in range(2):
        for dy in range(2):
            _px(img, x + dx, y + dy, PAL["sk3"] if (near and dx == 0 and dy == 0) else PAL["sk2"])


def _bright_arm(img, pts):
    """An arm drawn across the body: lighter sleeve with a dark edge below."""
    for (x, y) in pts:
        _px(img, x, y + 1, PAL["teal0"])
    for (x, y) in pts:
        _px(img, x, y, PAL["teal3"])


def pose(direction, name):
    """Martial arts poses: wide stance, body sunk low, arms doing the work."""
    img = canvas(FW, FH)
    low = 2 if name == "slam" else 1  # how far the body sinks into the stance
    leg_top = 18
    if direction in ("down", "up"):
        spread = 3 if name == "slam" else 2
        _leg(img, 5 - spread, leg_top, False)
        _leg(img, 8 + spread, leg_top, False)
        torso = TORSO_DOWN if direction == "down" else TORSO_UP
        head = HEAD_DOWN if direction == "down" else HEAD_UP
        paste(img, from_ascii(torso, KEYS), 0, 12 + low)
        paste(img, from_ascii(head, KEYS), 0, 2 + low)
        if name in ("strike_a", "strike_b"):
            right = name == "strike_b"
            sx = 12 if right else 3
            fx = 9 if right else 5
            # Striking arm crosses in front of the body, fist forward-low.
            _bright_arm(img, _line(sx, 13 + low, fx + (0 if right else 1), 17 + low))
            _fist(img, fx, 17 + low)
            # Guard hand up at the chest on the other side.
            gx = 3 if right else 12
            _sleeve(img, [(gx, 13 + low), (gx, 14 + low)], near=False)
        elif name == "raise":
            # Both arms up past the head, palms open to the sky.
            _sleeve(img, _line(2, 13 + low, 1, 2 + low))
            _sleeve(img, _line(13, 13 + low, 14, 2 + low))
            _px(img, 0, 1 + low, PAL["sk2"])
            _px(img, 15, 1 + low, PAL["sk2"])
        elif name == "slam":
            _sleeve(img, _line(3, 13 + low, 2, 20))
            _sleeve(img, _line(12, 13 + low, 13, 20))
            _fist(img, 1, 21)
            _fist(img, 13, 21)
    else:
        # Facing right. Back leg far behind, front leg planted forward.
        _leg(img, 3, leg_top, False, dark=True)
        _leg(img, 10, leg_top, False)
        lean = 1 if name in ("strike_a", "strike_b") else 0
        if name == "strike_b":
            # Far arm drives forward (behind the body).
            _sleeve(img, _line(8, 14 + low, 13, 14 + low), near=False)
        if name == "raise":
            _sleeve(img, _line(8, 14 + low, 13, 6 + low), near=False)
        paste(img, from_ascii(TORSO_SIDE, KEYS), lean, 12 + low)
        paste(img, from_ascii(HEAD_SIDE, KEYS), lean, 2 + low)
        if name == "strike_a":
            _bright_arm(img, _line(8, 14 + low, 13, 14 + low))
            _fist(img, 14, 14 + low)
        elif name == "strike_b":
            _fist(img, 14, 13 + low, near=False)
            _sleeve(img, _line(8, 14 + low, 7, 16 + low))  # near hand guards
        elif name == "raise":
            _bright_arm(img, _line(9, 14 + low, 14, 9 + low))
            _fist(img, 14, 7 + low)
        elif name == "slam":
            _bright_arm(img, _line(9, 15 + low, 13, 19))
            _fist(img, 14, 20)
    return outline(img)


def build(out_dir):
    sheet = canvas(FW * 9, FH * 3)
    for row, d in enumerate(("down", "up", "side")):
        for col in range(9):
            f = frame(d, col) if col < 5 else pose(d, POSES[col - 5])
            sheet[row * FH:(row + 1) * FH, col * FW:(col + 1) * FW] = f
    save(sheet, f"{out_dir}/player.png")
