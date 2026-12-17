class_name Elements
extends RefCounted
## The four elements and the plain tool hit, with their numbers in one place,
## and the rule for which one you can use right now.
##
## Stances: you switch between the four elements. Attacking in a stance
## only works near that element's source; otherwise it fizzles with no
## effect. The tool hit is its own button and always works.
## Sources:
##   Earth - a boulder lying nearby (it gets thrown)
##   Water - a body of water nearby
##   Fire  - a fire nearby
##   Air   - only while standing in wind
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


const ORDER := [EARTH, WATER, FIRE, AIR]


## Looks for the source of one element near `pos`.
##   boulders, fires: arrays of Node2D (only those still lying around)
##   winds: array of WindZone-like objects with contains(pos)
##   nearest_water: Callable(pos, reach) -> Vector2 (Vector2.INF if none)
## Returns {"found": bool, "source": Node2D or null, "point": Vector2}
## where point is where the power is drawn from (for the visual).
static func find_source(element: String, pos: Vector2, boulders: Array, fires: Array,
		winds: Array, nearest_water: Callable) -> Dictionary:
	var none := {"found": false, "source": null, "point": pos}
	match element:
		EARTH, FIRE:
			var best := none
			var best_d: float = STATS[element]["reach"]
			for n in (boulders if element == EARTH else fires):
				var d := pos.distance_to(n.global_position)
				if d <= best_d:
					best_d = d
					best = {"found": true, "source": n, "point": n.global_position}
			return best
		WATER:
			if nearest_water.is_valid():
				var w: Vector2 = nearest_water.call(pos, STATS[WATER]["reach"])
				if w != Vector2.INF:
					return {"found": true, "source": null, "point": w}
		AIR:
			for z in winds:
				if z.contains(pos):
					return {"found": true, "source": z, "point": pos}
	return none
