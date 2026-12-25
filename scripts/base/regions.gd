class_name Regions
extends RefCounted
## Every place on the world map, in one list: the base and the places you
## travel to. To add one, add an entry here and a spot for it on the map
## picture (tools/art/base.py). PLACEHOLDERS: the places, their names, their
## people and all numbers are stand-ins until Maziar decides them.
##
##   name, about - what the map says
##   pin       - where it is on art/world_map.png
##   resource  - what you mostly find there ("" = nothing)
##   person    - someone to find there, as a special Hush: {at: their cell,
##               guards: how many Hush to clear around them,
##               look: their row group in art/people.png}
##   needs     - the building that opens it ("" = open from the start)
##   size, seed, ponds [[centre, radius]], paths [Rect2i], earth [[centre, radius]]
##             - the lie of the land, in cells
##   trees     - share of ground with trees: [at the edges, inside]
##   pines     - share of the trees that are pines
##   rocks     - share of ground with rocks
##   start     - the cell you arrive in
##   logs, stones, hush - how many
##   sky, sun  - the light (see SunLight)

const BASE := "base"
const PRACTICE := "practice"
## In the order the map steps through them.
const ORDER := [BASE, "forest", "lake", "hills", PRACTICE]

const DATA := {
	"base": {
		"name": "Base", "about": "Your base.", "pin": Vector2(88, 66),
		"size": Vector2i(38, 28), "seed": 11, "start": Vector2i(19, 17),
		"ponds": [[Vector2(31, 22), 2.6]],
		"paths": [Rect2i(15, 13, 9, 6)],
		"trees": [0.45, 0.012], "pines": 0.3, "rocks": 0.006,
	},
	"forest": {
		"name": "Forest", "about": "Thick woods with piles of cut logs.", "pin": Vector2(34, 42),
		"resource": "wood", "needs": "",
		"person": {"at": Vector2i(36, 23), "guards": 3, "look": 0},
		"size": Vector2i(44, 32), "seed": 23, "start": Vector2i(6, 16),
		"ponds": [[Vector2(30, 8), 3.2]],
		"paths": [Rect2i(3, 16, 18, 1), Rect2i(20, 16, 1, 9), Rect2i(20, 24, 14, 1)],
		"trees": [0.6, 0.11], "pines": 0.6, "rocks": 0.01,
		"logs": 7, "stones": 0, "hush": 4,
		"sky": Color(0.46, 0.55, 0.7), "sun": Color(0.66, 0.6, 0.32),
	},
	"lake": {
		"name": "Lake", "about": "A big lake with stone along the shore.", "pin": Vector2(128, 86),
		"resource": "stone", "needs": "house_wood",
		"person": {"at": Vector2i(40, 24), "guards": 4, "look": 1},
		"size": Vector2i(48, 34), "seed": 37, "start": Vector2i(7, 28),
		"ponds": [[Vector2(25, 16), 8.5], [Vector2(33, 13), 5.0], [Vector2(17, 20), 4.5]],
		"paths": [Rect2i(4, 28, 14, 1)],
		"trees": [0.4, 0.02], "pines": 0.1, "rocks": 0.02,
		"logs": 3, "stones": 6, "hush": 7,
		"sky": Color(0.52, 0.58, 0.8), "sun": Color(0.7, 0.6, 0.38),
	},
	"hills": {
		"name": "Hills", "about": "Dry, rocky ground with lots of stone.", "pin": Vector2(138, 30),
		"resource": "stone", "needs": "house_stone",
		"person": {"at": Vector2i(24, 7), "guards": 5, "look": 2},
		"size": Vector2i(48, 34), "seed": 53, "start": Vector2i(24, 29),
		"ponds": [[Vector2(9, 8), 2.4]],
		"earth": [[Vector2(16, 14), 7.0], [Vector2(32, 11), 6.5], [Vector2(25, 21), 6.0], [Vector2(38, 22), 4.0]],
		"paths": [],
		"trees": [0.4, 0.015], "pines": 1.0, "rocks": 0.055,
		"logs": 3, "stones": 8, "hush": 10,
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
