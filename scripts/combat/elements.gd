class_name Elements
extends RefCounted
## The four elements and the plain tool hit, with their numbers in one place,
## and the rule for which one you can use right now.
##
## Stances: you switch between the four elements. Each stance has three
## attack buttons: light, AoE and heavy (see MOVES).
## Earth works anywhere on the ground: the dirt throw and the slam use the
## ground under you, and the heavy throw uses a nearby boulder or, if
## there is none, a small rock pulled from beside you.
## Water, fire and air only work near their source; otherwise the attack
## fizzles with no effect. They only have their light attack so far.
## The tool hit is its own button and always works.
## Sources:
##   Earth - a boulder lying nearby (it gets thrown)
##   Water - a body of water nearby
##   Fire  - a fire nearby
##   Air   - only while standing in wind
##
## All numbers are first guesses to be tuned by playing.

const TOOL := "tool"
## Earth's moves (they're attacks, not elements, but share the STATS table).
const EARTH_DIRT := "earth_dirt"
const EARTH_SLAM := "earth_slam"
const EARTH_PEBBLE := "earth_pebble"

const LIGHT := "light"
const AOE := "aoe"
const HEAVY := "heavy"
const SLOTS := [LIGHT, AOE, HEAVY]

## How long an attack's step forward (and the knock-back it causes) takes.
const STEP_TIME := 0.09
const EARTH := "earth"
const WATER := "water"
const FIRE := "fire"
const AIR := "air"

## kind: "swing" = short arc right in front of you, "bolt" = flies forward,
##       "gust" = wide cone push, "dirt" = spray of dry dirt in a cone,
##       "slam" = ring all around you.
## stun: seconds a hit target is stunned (optional).
## element: which element a move belongs to (for colours and hit effects).
## reach: how close the source must be (world pixels, 16 = one tile).
## step: "magical martial arts" movement, in world pixels. Every attack
##       moves you this far forward, and whatever it hits is knocked back by
##       the same amount, both over STEP_TIME seconds.
const STATS := {
	TOOL: {"kind": "swing", "damage": 1.0, "range": 24.0, "arc": 110.0,
		"step": 4.0, "cooldown": 0.3, "color": Color(0.95, 0.92, 0.85)},
	EARTH: {"kind": "bolt", "damage": 6.0, "speed": 210.0, "range": 150.0, "radius": 7.0,
		"step": 8.0, "cooldown": 0.7, "reach": 44.0, "color": Color(0.62, 0.55, 0.5)},
	WATER: {"kind": "bolt", "damage": 3.0, "speed": 270.0, "range": 140.0, "radius": 5.0,
		"step": 6.0, "cooldown": 0.35, "reach": 40.0, "color": Color(0.45, 0.75, 1.0)},
	FIRE: {"kind": "bolt", "damage": 4.0, "speed": 200.0, "range": 125.0, "radius": 5.0,
		"step": 6.0, "cooldown": 0.45, "reach": 48.0, "color": Color(1.0, 0.6, 0.2)},
	EARTH_DIRT: {"kind": "dirt", "element": EARTH, "damage": 1.0, "range": 42.0, "arc": 70.0,
		"step": 6.0, "stun": 1.0, "cooldown": 0.45, "color": Color(0.8, 0.66, 0.45)},
	EARTH_SLAM: {"kind": "slam", "element": EARTH, "damage": 2.0, "range": 40.0,
		"step": 5.0, "stun": 1.5, "cooldown": 1.6, "color": Color(0.72, 0.6, 0.45)},
	EARTH_PEBBLE: {"kind": "bolt", "element": EARTH, "damage": 3.0, "speed": 240.0,
		"range": 120.0, "radius": 4.0, "step": 8.0, "cooldown": 0.6, "color": Color(0.62, 0.55, 0.5)},
	AIR: {"kind": "gust", "damage": 1.0, "range": 72.0, "arc": 70.0,
		"step": 7.0, "cooldown": 0.5, "reach": 0.0, "color": Color(0.85, 0.95, 1.0)},
}

const NAMES := {TOOL: "Tool", EARTH: "Earth", WATER: "Water", FIRE: "Fire", AIR: "Air"}


static func stats(move: String) -> Dictionary:
	return STATS[move]


## Which element a move belongs to ("earth_slam" -> "earth").
static func element_of(move: String) -> String:
	return STATS[move].get("element", move)


## The move a stance's attack button uses, or "" if that stance has no
## such attack yet. Earth's heavy needs to know if a boulder is in reach.
static func move_for(stance: String, slot: String, boulder_near := false) -> String:
	if stance == EARTH:
		match slot:
			LIGHT:
				return EARTH_DIRT
			AOE:
				return EARTH_SLAM
			HEAVY:
				return EARTH if boulder_near else EARTH_PEBBLE
	return stance if slot == LIGHT else ""


## True if a stance only works near its source (earth works anywhere).
static func needs_source(stance: String) -> bool:
	return stance != EARTH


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
