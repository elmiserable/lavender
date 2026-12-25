"""The people you free. They stand like the hero (same body, see
character.py) in their own clothes and hair. Run build_all.py to regenerate.

people.png: per person five rows, one per direction as in player.png, and
twelve columns: the hero's idle frames, then the same with closed eyes.
PLACEHOLDERS until it is decided who these people are."""

import character
import rig
from character import ANGLES, ANIMS, head
from pixel import canvas, hexc, paste, save
from rig import FH, FW, render

# Dark to light: hair, clothes.
PEOPLE = [
    ([hexc("#4a2413"), hexc("#7a3a1c"), hexc("#a85426"), hexc("#d17a3a")],
     [hexc("#5a4320"), hexc("#86652c"), hexc("#b38d3c"), hexc("#dcb958")]),
    ([hexc("#55535f"), hexc("#83818c"), hexc("#b0aeb6"), hexc("#dcdadd")],
     [hexc("#54202b"), hexc("#7e2f37"), hexc("#a94646"), hexc("#cf6c5c")]),
    ([hexc("#14131c"), hexc("#23222e"), hexc("#343341"), hexc("#4c4b5b")],
     [hexc("#26422a"), hexc("#3a6038"), hexc("#55834a"), hexc("#7da863")]),
]


def _dress(hair, clothes):
    """From now on, everything rendered wears these colours."""
    character.KEYS.update(zip("hHkK", hair, strict=True))
    for part, ramp in (("hair", hair), ("tunic", clothes), ("sleeve", clothes)):
        rig.RAMP_RGBA[rig.MATS.index(part)] = ramp


def build(out_dir):
    poses = ANIMS["idle"][0] + ANIMS["blink"][0]
    sheet = canvas(FW * len(poses), FH * len(ANGLES) * len(PEOPLE))
    hero = dict(character.KEYS), rig.RAMP_RGBA.copy()
    for i, (hair, clothes) in enumerate(PEOPLE):
        _dress(hair, clothes)
        for row, deg in enumerate(ANGLES):
            for col, p in enumerate(poses):
                paste(sheet, render(p, deg, head)[0], col * FW, (i * len(ANGLES) + row) * FH)
    character.KEYS.update(hero[0])
    rig.RAMP_RGBA[:] = hero[1]
    save(sheet, f"{out_dir}/people.png")
