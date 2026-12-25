class_name Buildings
extends RefCounted
## What can be built in the base, in one list. A building needs its
## person, found out in the world, and resources, and opens the next place on the map.
## The costs are a first version to be tuned by playing. PLACEHOLDERS: which
## buildings there are and what they do, until Maziar decides them.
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
		"name": "Stone house", "prop": "house_stone", "person": "lake", "cost": {"wood": 6, "stone": 12, "clay": 6},
		"at": Vector2i(30, 15), "path": Rect2i(24, 15, 7, 2), "lamps": [Vector2i(26, 13)],
	},
	"house_big": {
		"name": "Big house", "prop": "house_big", "person": "hills", "cost": {"wood": 9, "stone": 18, "clay": 6, "metal": 6},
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
	return _list(DATA[id]["cost"])


## The same, but only what you don't have yet ("" = you have it all).
static func missing_text(id: String) -> String:
	var missing := {}
	for resource in DATA[id]["cost"]:
		var left: int = DATA[id]["cost"][resource] - Progress.bag.get(resource, 0)
		if left > 0:
			missing[resource] = left
	return _list(missing)


static func _list(amounts: Dictionary) -> String:
	var parts := PackedStringArray()
	for resource in amounts:
		parts.append("%d %s" % [amounts[resource], resource])
	return ", ".join(parts)
