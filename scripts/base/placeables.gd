class_name Placeables
extends RefCounted
## Everything you can place in the base, in one list. To add something: draw
## it, add it to PropLibrary under the same name, and add a line here.
##
##   name   - what the bar and the goals call it
##   cost   - resources it uses up, all given back when a decoration goes
##   needs  - the building that has to stand first
##   person - the place where the person who brings it is found
##   building - there is one, it can be moved but not removed, and its door
##            has to stay reachable
##   ruin   - was here before you: free, and only as many as there were
##   step   - how finely it can be placed, in world pixels (8 if left out)
##   prop   - its picture in PropLibrary, if that has another name
##   paint  - keeps placing while you hold the button

const MAKER := "decoration_maker"
## Laid on the ground tile by tile, so it isn't a thing that stands there.
const PAVING := "paving"

const DATA := {
	MAKER: {"name": "Decoration maker", "cost": {"wood": 9}, "person": "forest", "building": true},
	PAVING: {"name": "Paving", "cost": {}, "needs": MAKER, "step": 16, "paint": true},
	"fence": {"name": "Fence", "cost": {"wood": 1}, "needs": MAKER, "step": 16, "paint": true, "prop": "fence_post"},
	"bench": {"name": "Bench", "cost": {"wood": 2}, "needs": MAKER},
	"lantern": {"name": "Lantern", "cost": {"wood": 1, "metal": 1}, "needs": MAKER, "prop": "lamp"},
	"statue": {"name": "Statue", "cost": {"stone": 6}, "needs": MAKER},
	"ruin1": {"name": "Broken wall", "cost": {}, "ruin": true},
	"ruin2": {"name": "Broken wall", "cost": {}, "ruin": true},
	"ruin3": {"name": "Broken wall", "cost": {}, "ruin": true},
	"ruin4": {"name": "Broken wall", "cost": {}, "ruin": true},
	"ruin5": {"name": "Broken wall", "cost": {}, "ruin": true},
	"ruin6": {"name": "Broken wall", "cost": {}, "ruin": true},
	"ruin7": {"name": "Broken wall", "cost": {}, "ruin": true},
	"pillar1": {"name": "Pillar", "cost": {}, "ruin": true},
	"pillar2": {"name": "Pillar", "cost": {}, "ruin": true},
	"pillar3": {"name": "Pillar", "cost": {}, "ruin": true},
}


static func get_def(kind: String) -> Dictionary:
	return DATA.get(kind, {})


static func is_building(kind: String) -> bool:
	return get_def(kind).get("building", false)


static func is_ruin(kind: String) -> bool:
	return get_def(kind).get("ruin", false)


static func prop_of(kind: String) -> String:
	return get_def(kind).get("prop", kind)


## The closest spot to `at` where this kind may stand. Things on whole tiles
## stand in the middle of theirs, so fences and paving line up.
static func snap(kind: String, at: Vector2) -> Vector2:
	var step: int = get_def(kind).get("step", 8)
	if step == 16:
		return (at / 16.0).floor() * 16.0 + Vector2(8, 8)
	return (at / step).round() * step


## "9 wood, 6 stone"
static func list_text(amounts: Dictionary) -> String:
	var parts := PackedStringArray()
	for resource in amounts:
		parts.append("%d %s" % [amounts[resource], resource])
	return ", ".join(parts)
