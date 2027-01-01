# The base: ruins, free placement, decorations

Approved by Maziar on 2026-12-26. This is the first version of the base; the
other buildings follow one at a time.

## Why

The base should be a place players make their own. Today it has three fixed
building spots and three placeholder houses.

## What the player gets

- You arrive in a small clearing among overgrown ruins: mossy broken walls,
  pillars, cracked paving, and the map table. No houses.
- **Building mode**, only in the base: the camera zooms out and the game
  pauses. A see-through picture follows the pointer, green where it fits, red
  where it doesn't, with the reason in a few words. Steps of half a tile
  (8 px); fences and paving snap to whole tiles so they line up.
- Nothing overlaps, and every door stays reachable from the map table.
- Everything can be picked up and moved for free, except the map table.
  Removing a decoration gives back all it cost. Ruins can stay or go for free.
- **Decoration maker**: needs the person from the forest and 9 wood. Opens the
  lake on the map and unlocks decorations: paving (free, painted tile by tile),
  fence 1 wood, bench 2 wood, lantern 1 wood + 1 metal, statue 6 stone.
- **Land in three sizes.** Clearing (start). Village: after the decoration
  maker, 12 wood + 12 stone; opens the hills and the lake shore in the base.
  City: 18 stone, 12 clay, 12 metal.
- Attacks and fire damage nothing in the base.
- **Old saves**: people and resources stay. The three houses disappear and
  their full cost comes back. Opened places stay open.

## Controls

| | Keyboard and mouse | Controller | Touch |
|---|---|---|---|
| Open, close | B | Start | BUILD, DONE |
| Choose | wheel, Q / E | LB / RB | tap in the bar |
| Move | mouse or WASD | left stick | drag |
| Place | left click, Enter | A | PLACE |
| Pick up | the same, on a thing | A on it | tap it |
| Remove | right click, Delete | X | REMOVE |
| Cancel | Escape | B | CANCEL |

On touch the item floats a little above the finger and only lands on PLACE.

## Not in this version

Other buildings, improving buildings, a second person per place, walking into
houses. People from the lake and hills wait in the base.

## Approaches

1. Fixed spots, as built today: least work, no freedom.
2. Marked plots, you choose which: tidy, still not your own.
3. **Free placement (chosen by Maziar)**: needs a building mode for three
   control schemes, but the base becomes the player's own.

## Calls made while planning

- Fences connect by themselves to a fence one tile away, so nothing needs
  a rotate button.
- A removed ruin shows up in the bar, so it can be put back.
- Buildings can be moved but not removed.
- The spot where you arrive stays free.
- At most 250 things, to keep phones smooth.
