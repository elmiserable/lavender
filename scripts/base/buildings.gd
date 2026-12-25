class_name Buildings
extends RefCounted
## What can be built in the base, in one list. A building needs its
## person, found out in the world, and resources, and opens the next place on the map.
## PLACEHOLDERS: which buildings there are, what they cost and what they do
## are stand-ins until Maziar decides them.
##
##   prop    - its picture (see PropLibrary)
##   person  - the place where the person who brings it is found
##   cost    - resources it uses up
##   at      - the cell in front of its door
##   path    - the paving laid from the square to its door
##   lamps   - cells where lamps appear with it

const ORDER := ["house_wood", "house_stone", "house_big"]

const DATA := {
	"house_wood": {
		"name": "Wooden house", "prop": "house_wood", "person": "forest", "cost": {"wood": 9},
		"at": Vector2i(8, 15), "path": Rect2i(8, 15, 7, 2), "lamps": [Vector2i(12, 13)],
	},
	"house_stone": {
		"name": "Stone house", "prop": "house_stone", "person": "lake", "cost": {"stone": 12, "wood": 6},
		"at": Vector2i(30, 15), "path": Rect2i(24, 15, 7, 2), "lamps": [Vector2i(26, 13)],
	},
	"house_big": {
		"name": "Big house", "prop": "house_big", "person": "hills", "cost": {"stone": 18, "wood": 9},
		"at": Vector2i(19, 10), "path": Rect2i(18, 10, 3, 3), "lamps": [Vector2i(15, 11), Vector2i(23, 11)],
	},
}


## The place that opens once `id` stands ("" = none).
static func opens(id: String) -> String:
	for region in Regions.ORDER:
		if Regions.get_def(region).get("needs", "") == id:
			return region
	return ""


## "9 wood, 6 stone"
static func cost_text(id: String) -> String:
	var parts := PackedStringArray()
	for resource in DATA[id]["cost"]:
		parts.append("%d %s" % [DATA[id]["cost"][resource], resource])
	return ", ".join(parts)
