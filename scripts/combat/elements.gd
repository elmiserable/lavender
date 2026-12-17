class_name Elements
extends RefCounted
## The four elements and the plain tool hit, with their numbers in one place,
## and the rule for which one you can use right now.
##
## Rule: an element only works near its source.
##   Earth - a boulder lying nearby (it gets thrown)
##   Water - a body of water nearby
##   Fire  - a fire nearby
##   Air   - only while standing in wind
## With no source nearby you get the weak tool hit.
## If several sources are in reach, the closest one wins (wind counts as
## being as far away as its reach, so a boulder, pond or fire right next to
## you takes priority over the wind you're standing in).
##
## All numbers are first guesses to be tuned by playing.

const TOOL := "tool"
const EARTH := "earth"
const WATER := "water"
const FIRE := "fire"
const AIR := "air"

## kind: "swing" = short arc right in front of you, "bolt" = flies forward,
##       "gust" = wide cone push.
## reach: how close the source must be (world pixels, 16 = one tile).
const STATS := {
	TOOL: {"kind": "swing", "damage": 1.0, "range": 24.0, "arc": 110.0,
		"push": 40.0, "cooldown": 0.3, "color": Color(0.95, 0.92, 0.85)},
	EARTH: {"kind": "bolt", "damage": 6.0, "speed": 210.0, "range": 150.0, "radius": 7.0,
		"push": 140.0, "cooldown": 0.7, "reach": 44.0, "color": Color(0.62, 0.55, 0.5)},
	WATER: {"kind": "bolt", "damage": 3.0, "speed": 270.0, "range": 140.0, "radius": 5.0,
		"push": 170.0, "cooldown": 0.35, "reach": 40.0, "color": Color(0.45, 0.75, 1.0)},
	FIRE: {"kind": "bolt", "damage": 4.0, "speed": 200.0, "range": 125.0, "radius": 5.0,
		"push": 30.0, "cooldown": 0.45, "reach": 48.0, "color": Color(1.0, 0.6, 0.2)},
	AIR: {"kind": "gust", "damage": 1.0, "range": 72.0, "arc": 70.0,
		"push": 280.0, "cooldown": 0.5, "reach": 0.0, "color": Color(0.85, 0.95, 1.0)},
}

const NAMES := {TOOL: "Tool", EARTH: "Earth", WATER: "Water", FIRE: "Fire", AIR: "Air"}


static func stats(element: String) -> Dictionary:
	return STATS[element]


## Decides which element the player can use at `pos`.
##   boulders, fires: arrays of Node2D (only those still lying around)
##   winds: array of WindZone-like objects with contains(pos)
##   nearest_water: Callable(pos, reach) -> Vector2 (Vector2.INF if none)
## Returns {"element": String, "source": Node2D or null, "point": Vector2}
## where point is where the power is drawn from (for the visual).
static func pick(pos: Vector2, boulders: Array, fires: Array, winds: Array,
		nearest_water: Callable) -> Dictionary:
	var best := {"element": TOOL, "source": null, "point": pos}
	var best_dist := INF

	for b in boulders:
		var d := pos.distance_to(b.global_position)
		if d <= STATS[EARTH]["reach"] and d < best_dist:
			best_dist = d
			best = {"element": EARTH, "source": b, "point": b.global_position}
	for f in fires:
		var d := pos.distance_to(f.global_position)
		if d <= STATS[FIRE]["reach"] and d < best_dist:
			best_dist = d
			best = {"element": FIRE, "source": f, "point": f.global_position}
	if nearest_water.is_valid():
		var w: Vector2 = nearest_water.call(pos, STATS[WATER]["reach"])
		if w != Vector2.INF:
			var d := pos.distance_to(w)
			if d < best_dist:
				best_dist = d
				best = {"element": WATER, "source": null, "point": w}
	if best["element"] == TOOL:
		for z in winds:
			if z.contains(pos):
				best = {"element": AIR, "source": z, "point": pos}
				break
	return best
