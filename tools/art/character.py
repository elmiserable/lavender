"""The player character, 16x24 per frame, seen from the front-top (3/4 view).

Sheet layout (player.png): 5 columns x 3 rows.
  rows:    0 = facing down, 1 = facing up, 2 = facing right (left is mirrored)
  columns: 0 = idle, 1..4 = walk cycle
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


def build(out_dir):
    sheet = canvas(FW * 5, FH * 3)
    for row, d in enumerate(("down", "up", "side")):
        for col in range(5):
            f = frame(d, col)
            sheet[row * FH:(row + 1) * FH, col * FW:(col + 1) * FW] = f
    save(sheet, f"{out_dir}/player.png")
