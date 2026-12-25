# Resources gathered with the elements: implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** each of four resources can only be gathered with its own element.

**Architecture:** `LooseBody` (piles) gets a "needs" element; a new
`ResourceSource` is the fixed, bigger kind. Attacks pass their element along.
`RegionLayout` places both beside wind, water and fires listed in `Regions`.

**Tech stack:** Godot 4.7.2, GDScript, GUT; pictures from `tools/art/`.

**Spec:** docs/superpowers/specs/2026-12-25-resources-design.md

## Global constraints
- wood = air, stone = earth, clay = water, metal = fire; nothing else works.
- Pile 3, big source 6. Costs exactly as in the spec.
- Works with keyboard + mouse, controller and touch, no new buttons.
- Original generated art only. Commit `.import` and `.uid` files.

## Review focus
- A save from before clay and metal loads with 0 of each (Task 3).
- One swing hits a source once, and a finished source gives only once (Task 1).
- Putting the hills fire out doesn't end gathering: it relights (Task 4).
- Logs set on fire by any route give nothing (Task 1).
- Aim assist never prefers a pile over an enemy (Task 1).

### Task 1: the rule
**Files:** modify `scripts/physics/loose_body.gd`, `scripts/physics/forces.gd`,
`scripts/combat/projectile.gd`, `scripts/combat/player_combat.gd`; create
`scripts/base/resource_source.gd`, `scripts/base/need_sign.gd`; test
`tests/unit/test_resources.gd`.

**Produces:** `LooseBody.hurt(damage: float, dir := Vector2.ZERO, element := "") -> bool`;
`LooseBody.needs() -> String`; `ResourceSource.create(kind: String) -> ResourceSource`,
`.work(element: String, damage: float, dir := Vector2.ZERO) -> bool` (true when
it gave way), `.needs() -> String`, `.hit_center() -> Vector2`, signal `gathered`;
group `gather` for everything with a need; `NeedSign.shake()`.

- [ ] Failing tests: each kind gives only to its element; wrong element changes
  no health and shakes the sign; burnt logs give 0; a source gives 6 once;
  gust, slam and bolts reach sources; assist picks an enemy over a pile.
- [ ] Run, see them fail; implement; run, see them pass; commit.

### Task 2: pictures
**Files:** `tools/art/base.py`, `tools/art/normals.py`, `art/`.
Dead tree, rock face, clay bank, ore vein (3 looks each, side by side), clay
and ore lumps, clay and metal icons, element signs (earth, water, fire, air).
- [ ] Draw, build, look at them enlarged, import, commit.

### Task 3: bag, costs, texts
**Files:** `scripts/base/progress.gd`, `buildings.gd`, `base_builder.gd`,
`scripts/ui/goal_panel.gd`; tests in `test_base.gd`.
**Produces:** `Progress.RESOURCES == ["wood", "stone", "clay", "metal"]`;
`Buildings.missing_text(id: String) -> String`.
- [ ] Failing tests: old save loads; costs from the spec; the spot names only
  what is missing; following the goals, one full trip to each place pays for
  everything. Implement, pass, commit.

### Task 4: places
**Files:** `scripts/base/regions.gd`, `scripts/world/region_layout.gd`,
`scripts/world.gd`; tests in `test_base.gd`, `test_resources.gd`.
**Produces:** region keys `wind: [Rect2i]`, `fires: [Vector2i]`, and counts
`logs, dead_trees, stones, rock_faces, clay, clay_banks, ore, ore_veins`.
- [ ] Failing tests: counts match and all are reachable; every log pile and
  dead tree is in wind, clay within water's reach, ore near a fire; in the
  running game each kind can be gathered with keyboard, controller and touch.
  Implement, pass, commit.

### Task 5: finish
- [ ] README, screenshots of each place, whole test suite, pull request.
