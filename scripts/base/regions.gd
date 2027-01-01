class_name Regions
extends RefCounted
## Every place on the world map, in one list: the base and the places you
## travel to. To add one, add an entry here and a spot for it on the map
## picture (tools/art/base.py). The base has its own land, see BaseLand. PLACEHOLDERS: the places, their names, their
## people and all numbers are stand-ins until Maziar decides them.
##
##   name, about - what the map says
##   pin       - where it is on art/world_map.png
##   resource  - what you find there ("" = nothing)
##   person    - someone to find there, as a special Hush: {at: their cell,
##               guards: how many Hush to clear around them,
##               look: their row group in art/people.png}
##   needs     - what opens it: a building, or a size of the base (see
##               BaseLand.SIZES; "" = open from the start)
##   closed    - what the map says until then
##   size, seed, ponds [[centre, radius]], paths [Rect2i], earth [[centre, radius]]
##             - the lie of the land, in cells
##   trees     - share of ground with trees: [at the edges, inside]
##   pines     - share of the trees that are pines
##   rocks     - share of ground with rocks
##   start     - the cell you arrive in
##   wind      - clearings where it always blows [Rect2i]
##   fires     - cells with a fire, which lights itself again if it goes out
##   logs, stones, clay, ore - how many small piles, each beside its element
##   dead_trees, rock_faces, clay_banks, ore_veins - how many big sources
##   hush      - how many
##   sky, sun  - the light (see SunLight)

const BASE := "base"
const PRACTICE := "practice"
## In the order the map steps through them.
const ORDER := [BASE, "forest", "lake", "hills", PRACTICE]

const DATA := {
	"base": {
		"name": "Base", "about": "Your base.", "pin": Vector2(88, 66),
		"size": Vector2i(46, 29), "seed": 11, "start": Vector2i(22, 15),
	},
	"forest": {
		"name": "Forest", "about": "Thick woods with windy clearings. The wind brings down dead trees.", "pin": Vector2(34, 42),
		"resource": "wood", "needs": "",
		"person": {"at": Vector2i(36, 23), "guards": 3, "look": 0},
		"size": Vector2i(44, 32), "seed": 23, "start": Vector2i(6, 16),
		"ponds": [[Vector2(30, 8), 3.2]],
		"paths": [Rect2i(3, 16, 18, 1), Rect2i(20, 16, 1, 9), Rect2i(20, 24, 14, 1)],
		"trees": [0.6, 0.11], "pines": 0.6, "rocks": 0.01,
		"wind": [Rect2i(9, 5, 9, 7), Rect2i(24, 13, 8, 7), Rect2i(7, 21, 9, 6)],
		"logs": 7, "dead_trees": 3, "hush": 4,
		"sky": Color(0.46, 0.55, 0.7), "sun": Color(0.66, 0.6, 0.32),
	},
	"lake": {
		"name": "Lake", "about": "A big lake with clay in its banks and stone around it.", "pin": Vector2(128, 86),
		"resource": "stone, clay", "needs": "decoration_maker", "closed": "Opens when you build the decoration maker.",
		"person": {"at": Vector2i(40, 24), "guards": 4, "look": 1},
		"size": Vector2i(48, 34), "seed": 37, "start": Vector2i(7, 28),
		"ponds": [[Vector2(25, 16), 8.5], [Vector2(33, 13), 5.0], [Vector2(17, 20), 4.5]],
		"paths": [Rect2i(4, 28, 14, 1)],
		"trees": [0.4, 0.02], "pines": 0.1, "rocks": 0.02,
		"stones": 6, "clay": 2, "clay_banks": 3, "hush": 7,
		"sky": Color(0.52, 0.58, 0.8), "sun": Color(0.7, 0.6, 0.38),
	},
	"hills": {
		"name": "Hills", "about": "Dry, rocky ground. Fires burn beside veins of ore.", "pin": Vector2(138, 30),
		"resource": "stone, metal", "needs": "village", "closed": "Opens when you clear forest to make your base a village.",
		"person": {"at": Vector2i(24, 7), "guards": 5, "look": 2},
		"size": Vector2i(48, 34), "seed": 53, "start": Vector2i(24, 29),
		"ponds": [[Vector2(9, 8), 2.4]],
		"earth": [[Vector2(16, 14), 7.0], [Vector2(32, 11), 6.5], [Vector2(25, 21), 6.0], [Vector2(38, 22), 4.0]],
		"paths": [],
		"trees": [0.4, 0.015], "pines": 1.0, "rocks": 0.055,
		"fires": [Vector2i(14, 13), Vector2i(34, 13)],
		"stones": 8, "rock_faces": 2, "ore": 2, "ore_veins": 3, "hush": 10,
		"sky": Color(0.55, 0.5, 0.68), "sun": Color(0.72, 0.57, 0.34),
	},
	"practice": {
		"name": "Practice ground", "about": "Dummies, a campfire, water and wind to try your attacks on.",
		"pin": Vector2(42, 90), "needs": "",
	},
}


static func get_def(id: String) -> Dictionary:
	return DATA.get(id, DATA[BASE])


static func has_person(id: String) -> bool:
	return get_def(id).has("person")


## The resources a place has.
static func gives(id: String) -> PackedStringArray:
	return str(get_def(id).get("resource", "")).split(", ", false)
