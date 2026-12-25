# Resources gathered with the elements: design

**Why:** the four elements are the player's tools. Gathering should make each
of them matter, and pay for the buildings in the base.

## Decided by Maziar (2026-12-25)
- Four resources, each gathered ONLY with its own element: wood = air,
  stone = earth, clay = water, metal = fire.
- They sit right beside their element (wind, water, a fire). No puzzles yet.
- The first version, as described below, including the house costs.

## What it does
- **Small piles** (logs, stones, clay lumps, ore lumps) give 3, can be pushed.
  **Big sources** (dead tree, rock face, clay bank, ore vein) give 6 and take
  about three good hits, changing how they look with each.
- Any move of the right element counts. The wrong one gives nothing: a dull
  sound, and the sign over it shakes. Logs that burn up give nothing.
- A sign with the element's symbol shows over whatever is close.
- One trip holds: forest 7 log piles + 3 dead trees in windy clearings; lake
  6 stone piles + 2 clay lumps + 3 clay banks at the lake; hills 8 stone
  piles + 2 rock faces, and 2 ore lumps + 3 ore veins around fires. All of it
  is back on the next trip.
- Costs: wooden house 9 wood; stone house 6 wood, 12 stone, 6 clay; big house
  9 wood, 18 stone, 6 clay, 6 metal.
- Four counters in the corner. A building spot shows what is still missing.
- Old saves keep working; clay and metal start at 0.
- Controls: the existing attacks on keyboard + mouse, controller and touch,
  no new buttons. The light aim assist (never the mouse) also bends toward
  things the current stance can gather, if no enemy is in the way.

## Not in this version
Lavender, food, jobs for people, anything that gathers for you.

## Approaches
1. **Beside the element (picked):** quick to play, may get routine.
2. Bring the element there: every spot a small puzzle, slower and more layout.
3. Piles easy, big sources tricky: a choice per trip, but more to build first.

In code: extend `LooseBody` for piles and add one `ResourceSource` class for
the big ones, both answering to the same `gather` group, rather than four
separate classes or making fixed things pretend to be loose bodies.
