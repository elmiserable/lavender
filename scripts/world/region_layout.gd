class_name RegionLayout
extends RefCounted
## Turns an entry of Regions into land and objects. The same entry always
## gives the same place, so every player sees the same world and tests can
## check it.

const World := preload("res://scripts/world.gd")
## How far the Hush around a special one stand from it, in world pixels.
const GUARD_RING := 38.0
## What a place can hold to gather: the count in Regions -> the object.
const GATHER := {"dead_trees": "dead_tree", "logs": "logs", "rock_faces": "rock_face", "stones": "stones",
	"clay_banks": "clay_bank", "clay": "clay_lumps", "ore_veins": "ore_vein", "ore": "ore_lumps"}


## Which tile goes where: grid[y][x]. In the base, paving appears with each
## building that stands.
static func make_grid(id: String, built: Array = []) -> Array:
	var def := Regions.get_def(id)
	var size: Vector2i = def["size"]
	var rng := RandomNumberGenerator.new()
	rng.seed = def["seed"]
	var g := []
	for y in size.y:
		var row := []
		for x in size.x:
			var edge := mini(mini(x, y), mini(size.x - 1 - x, size.y - 1 - y))
			# Water all around, with a wavy shore.
			var shore := 1.3 + sin(x * 0.55 + def["seed"]) * 0.7 + sin(y * 0.7 + def["seed"] * 2.0) * 0.7
			row.append(World.Tile.WATER if edge < maxf(1.0, shore) else World.Tile.GRASS)
		g.append(row)
	for spot in def.get("earth", []):
		_blob(g, spot, World.Tile.DIRT, rng)
	for spot in def.get("ponds", []):
		_blob(g, spot, World.Tile.WATER, rng)
	for r in def.get("paths", []):
		_pave(g, r)
	if id == Regions.BASE:
		for b in built:
			_pave(g, Buildings.DATA[b]["path"])
	return g


static func _blob(g: Array, spot: Array, tile: int, rng: RandomNumberGenerator) -> void:
	for y in g.size():
		for x in g[0].size():
			if g[y][x] != World.Tile.WATER \
					and Vector2(x, y).distance_to(spot[0]) < spot[1] + rng.randf_range(-0.6, 0.6):
				g[y][x] = tile


static func _pave(g: Array, r: Rect2i) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if g[y][x] != World.Tile.WATER:
				g[y][x] = World.Tile.STONE


## Cells nothing solid may grow in: where you arrive, and the building spots.
static func clear_areas(id: String) -> Array:
	var start: Vector2i = Regions.get_def(id)["start"]
	var out := [Rect2i(start - Vector2i(3, 3), Vector2i(7, 6))]
	if id == Regions.BASE:
		for b in Buildings.ORDER:
			var at: Vector2i = Buildings.DATA[b]["at"]
			out.append(Rect2i(at - Vector2i(4, 6), Vector2i(9, 11)))
			out.append((Buildings.DATA[b]["path"] as Rect2i).grow(1))
	return out


## Where every object goes: [{kind, pos}], pos in world pixels. Besides
## props there are the things to gather (see GATHER), "wind" (with "size"),
## "campfire", "hush" (with "body", its shape), and
## "person" (with "look"): the special Hush, with a ring of "guard" Hush.
## `reachable` cells are the ones you can walk to from the start.
static func plan(id: String) -> Array:
	var def := Regions.get_def(id)
	var g := make_grid(id, Buildings.ORDER if id == Regions.BASE else [])
	var rng := RandomNumberGenerator.new()
	rng.seed = def["seed"] * 7919 + 3
	var taken := {}
	for r in clear_areas(id):
		_reserve(taken, r)
	var out := []
	# What the trip is for goes first, spread out and never where you can't get.
	var walkable := reachable(g, def["start"])
	var spots := []
	for c: Vector2i in walkable:
		if Vector2(c).distance_to(def["start"]) > 7.0 and not World._near_water(g, c.x, c.y):
			spots.append(c)
	if def.has("person"):
		var at: Vector2i = def["person"]["at"]
		out.append({"kind": "person", "pos": _center(at), "look": def["person"]["look"]})
		var guards: int = def["person"]["guards"]
		for i in guards:
			var around := Vector2.from_angle(TAU * i / guards + 0.5) * GUARD_RING
			out.append({"kind": "hush", "guard": true, "pos": _center(at) + around, "body": i % HushEnemy.BODIES})
		_reserve(taken, Rect2i(at - Vector2i(3, 3), Vector2i(7, 7)))
	for r: Rect2i in def.get("wind", []):
		out.append({"kind": "wind", "pos": Vector2(r.position) * World.TILE_SIZE,
			"size": Vector2(r.size) * World.TILE_SIZE})
	for c: Vector2i in def.get("fires", []):
		out.append({"kind": "campfire", "pos": _center(c) + Vector2(0, 5)})
		_reserve(taken, Rect2i(c - Vector2i.ONE, Vector2i(3, 3)))
	for key in GATHER:
		var kind: String = GATHER[key]
		var big := ResourceSource.KINDS.has(kind)
		var needs: String = (ResourceSource.KINDS if big else LooseBody.KINDS)[kind]["needs"]
		var beside := spots.filter(func(c: Vector2i) -> bool: return _is_beside(needs, c, def, g))
		for i in def.get(key, 0):
			var c := _far_spot(beside, taken, rng)
			out.append({"kind": kind, "pos": _center(c) + Vector2(0, 5)})
			_reserve(taken, Rect2i(c - Vector2i(2 if big else 1, 1), Vector2i(5 if big else 3, 3)))
	for i in def.get("hush", 0):
		var c := _far_spot(spots, taken, rng)
		out.append({"kind": "hush", "pos": _center(c) + Vector2(0, 5), "body": i % HushEnemy.BODIES})
		_reserve(taken, Rect2i(c - Vector2i.ONE, Vector2i(3, 3)))
	for r: Rect2i in def.get("wind", []):
		_reserve(taken, r)  # clearings stay clear of other trees
	# Then the plants and rocks around it.
	for y in g.size():
		for x in g[0].size():
			var c := Vector2i(x, y)
			var tile: int = g[y][x]
			if tile == World.Tile.WATER or tile == World.Tile.STONE or taken.has(c) or World._near_water(g, x, y):
				continue
			var edge := mini(mini(x, y), mini(g[0].size() - 1 - x, g.size() - 1 - y))
			var pos := _center(c) + Vector2(rng.randf_range(-4, 4), rng.randf_range(-3, 3))
			var roll := rng.randf()
			var trees: float = def["trees"][0] if edge <= 4 else def["trees"][1]
			var rocks: float = def["rocks"]
			if roll < trees and tile == World.Tile.GRASS:
				var pine: bool = rng.randf() < def["pines"]
				out.append({"kind": "tree_pine" if pine else ["tree_oak", "tree_oak2"][rng.randi() % 2],
					"pos": pos + Vector2(0, 6)})
				_reserve(taken, Rect2i(c - Vector2i.ONE, Vector2i(3, 3)))
				continue
			roll = rng.randf()
			if roll < rocks:
				out.append({"kind": ["rock", "rock_small"][rng.randi() % 2], "pos": pos})
				taken[c] = true
			elif tile != World.Tile.GRASS:
				continue
			elif roll < rocks + 0.025:
				out.append({"kind": ["bush", "bush_berry"][rng.randi() % 2], "pos": pos})
				taken[c] = true
			elif roll < rocks + 0.1:
				out.append({"kind": "flowers%d" % (rng.randi() % 4), "pos": pos})
			elif roll < rocks + 0.22:
				out.append({"kind": "tuft", "pos": pos})
	return out


## True if something that `needs` an element can be gathered at cell `c`:
## well inside the wind, a step from the lake, or around a fire.
static func _is_beside(needs: String, c: Vector2i, def: Dictionary, g: Array) -> bool:
	match needs:
		Elements.AIR:
			return def.get("wind", []).any(func(r: Rect2i) -> bool: return r.grow(-1).has_point(c))
		Elements.WATER:
			var edge := mini(mini(c.x, c.y), mini(g[0].size() - 1 - c.x, g.size() - 1 - c.y))
			return edge > 5 and [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN].any(
				func(d: Vector2i) -> bool: return World._near_water(g, c.x + d.x, c.y + d.y))
		Elements.FIRE:
			return def.get("fires", []).any(func(f: Vector2i) -> bool:
				return Vector2(f).distance_to(c) >= 2.0 and Vector2(f).distance_to(c) <= 3.0)
	return true


static func _reserve(taken: Dictionary, r: Rect2i) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			taken[Vector2i(x, y)] = true


static func _center(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * World.TILE_SIZE


## The best of a few random free cells: the one furthest from what's there.
static func _far_spot(spots: Array, taken: Dictionary, rng: RandomNumberGenerator) -> Vector2i:
	var best := Vector2i.ZERO
	var best_room := -1.0
	for i in 60:
		var c: Vector2i = spots[rng.randi() % spots.size()]
		if taken.has(c):
			continue
		var room := 6.0
		for dy in range(-5, 6):
			for dx in range(-5, 6):
				if taken.has(c + Vector2i(dx, dy)):
					room = minf(room, Vector2(dx, dy).length())
		if room > best_room:
			best_room = room
			best = c
	return best


## All cells you can walk to from `start`, going around water.
static func reachable(g: Array, start: Vector2i) -> Array:
	var seen := {start: true}
	var queue := [start]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_back()
		for step in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var n: Vector2i = c + step
			if n.y < 0 or n.y >= g.size() or n.x < 0 or n.x >= g[0].size() or seen.has(n):
				continue
			if g[n.y][n.x] != World.Tile.WATER:
				seen[n] = true
				queue.append(n)
	return seen.keys()


static func plan_tall_grass(id: String, g: Array) -> Array:
	var clear := clear_areas(id)
	return World.scatter_tall_grass(g, Regions.get_def(id)["seed"], clear)
