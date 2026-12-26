class_name BaseLand
extends RefCounted
## The land of the base: how much of it is open, the ruins that were here
## before you, the lake, and the forest around it.

const World := preload("res://scripts/world.gd")

## Clearing forest takes you from one size to the next.
##   id   - what Regions "needs" to open a place
##   area - the open land, in cells
##   cost - what clearing up to this size takes
const SIZES := [
	{"id": "clearing", "name": "Clearing", "area": Rect2i(13, 6, 18, 14), "cost": {}},
	{"id": "village", "name": "Village", "area": Rect2i(7, 4, 29, 19), "cost": {"wood": 12, "stone": 12}},
	{"id": "city", "name": "City", "area": Rect2i(3, 3, 40, 24), "cost": {"stone": 18, "clay": 12, "metal": 12}},
]
## What stood here before you: [kind, where its feet are].
const RUINS := [
	["ruin7", Vector2(272, 120)], ["ruin5", Vector2(440, 120)], ["ruin3", Vector2(248, 304)],
	["ruin4", Vector2(424, 304)], ["pillar1", Vector2(264, 168)], ["pillar2", Vector2(456, 168)],
	["pillar3", Vector2(264, 264)], ["pillar1", Vector2(456, 264)],
	["ruin1", Vector2(160, 144)], ["ruin2", Vector2(504, 144)], ["pillar2", Vector2(152, 280)],
	["ruin6", Vector2(200, 416)], ["ruin3", Vector2(632, 120)], ["pillar3", Vector2(80, 240)],
]
## The old paving, with tiles missing here and there.
const OLD_PAVING := [Rect2i(17, 10, 11, 7), Rect2i(6, 13, 12, 2), Rect2i(28, 13, 7, 2), Rect2i(21, 5, 2, 6),
	Rect2i(21, 16, 2, 8), Rect2i(9, 15, 2, 8), Rect2i(10, 21, 13, 2)]
## Middle and radii, in cells.
const LAKE := [Vector2(41.0, 20.5), Vector2(10.0, 7.5)]
## Room between two trees of the forest, in world pixels.
const TREE_GAP := Vector2(30, 27)


static func area_px(land: int) -> Rect2:
	var a: Rect2i = SIZES[land]["area"]
	return Rect2(a.position * World.TILE_SIZE, a.size * World.TILE_SIZE)


## How many ruins of this kind there were.
static func ruin_count(kind: String) -> int:
	return RUINS.filter(func(r: Array) -> bool: return r[0] == kind).size()


## Adds the lake and the paving to the land. `changes` holds what you laid
## or lifted yourself: cell -> is it paved?
static func shape(g: Array, changes := {}) -> void:
	for y in g.size():
		for x in g[0].size():
			var c := Vector2i(x, y)
			if ((Vector2(c) + Vector2(0.5, 0.5) - LAKE[0]) / LAKE[1]).length() < 1.0:
				g[y][x] = World.Tile.WATER
			if g[y][x] != World.Tile.WATER and changes.get(c, is_old_paving(c)):
				g[y][x] = World.Tile.STONE


static func is_old_paving(c: Vector2i) -> bool:
	return posmod(c.x * 73856093 ^ c.y * 19349663, 100) < 82 \
		and OLD_PAVING.any(func(r: Rect2i) -> bool: return r.has_point(c))


## The forest around the open land. Opening more land only takes trees away,
## all others stay where they were.
static func plan_trees(g: Array, land: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = Regions.get_def(Regions.BASE)["seed"]
	var open := area_px(land)
	# A tree's foot stays a little further off below, where its crown hangs
	# over the open land.
	open = Rect2(open.position - Vector2(6, 2), open.size + Vector2(12, 18))
	var size := Vector2(g[0].size(), g.size()) * World.TILE_SIZE
	var out := []
	var y := 14.0
	while y < size.y:
		var x := 8.0
		while x < size.x:
			var at := Vector2(x + rng.randf_range(-8, 8), y + rng.randf_range(-6, 6)).round()
			var kind := "tree_pine" if rng.randf() < 0.35 else "tree_oak"
			if rng.randf() < 0.5 and kind == "tree_oak":
				kind = "tree_oak2"
			x += TREE_GAP.x
			var cell := Vector2i((at / World.TILE_SIZE).floor())
			if open.has_point(at) or cell.y >= g.size() or cell.x < 0 or cell.x >= g[0].size() \
					or g[cell.y][cell.x] == World.Tile.WATER or World._near_water(g, cell.x, cell.y):
				continue
			if RUINS.any(func(r: Array) -> bool: return absf(r[1].x - at.x) < 60.0 and absf(r[1].y - at.y) < 14.0):
				continue
			out.append({"kind": kind, "pos": at})
		y += TREE_GAP.y
	return out


## Flowers and tufts, everywhere from the start: most are still under trees.
static func plan_plants(g: Array) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = Regions.get_def(Regions.BASE)["seed"] * 31
	var out := []
	for y in g.size():
		for x in g[0].size():
			var roll := rng.randf()
			var at := Vector2(x + rng.randf(), y + rng.randf()) * World.TILE_SIZE
			var look := rng.randi() % 4
			if roll < 0.24 and g[y][x] != World.Tile.WATER and not World._near_water(g, x, y):
				out.append({"kind": "flowers%d" % look if roll < 0.1 else "tuft", "pos": at})
	return out
