"""Regenerates every PNG in art/ from code.

    python3 tools/art/build_all.py            (run from the project folder)

All art in the game is original and made by these scripts, so changing a
colour in pixel.py's PAL and re-running restyles the whole game."""

import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import base  # noqa: E402
import character  # noqa: E402
import combat  # noqa: E402
import hush  # noqa: E402
import normals  # noqa: E402
import people  # noqa: E402
import props  # noqa: E402
import tiles  # noqa: E402
import title  # noqa: E402

out = os.path.join(HERE, "..", "..", "art")
os.makedirs(out, exist_ok=True)
tiles.build(out)
props.build(out)
character.build(out)
combat.build(out)
hush.build(out)
people.build(out)
base.build(out)
title.build(out)
normals.build(out)  # last: it reads the pictures made above
print("art written to", os.path.normpath(out))
