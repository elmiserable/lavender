class_name Placement
extends RefCounted
## The rules of what fits where in the base. It looks at the land and at what
## stands there, never at nodes, so tests and building mode ask the same
## thing. Make a new one after every change: it remembers what it worked out.

const World := preload("res://scripts/world.gd")
## Walking is checked on squares this big (half a tile).
const CELL := 8
## How far from a wall you have to stay to get past (your size and a bit).
const ROOM := 5.0

var area: Rect2
var _grid: Array
var _placed: Array[Placed]
var _start: Vector2
var _size: Vector2i
## 1 = you can't stand there. First without anything placed, then with
## everything except one thing (see _blocked_without).
var _land_blocked := PackedByteArray()
var _blocked := {}
var _reach := {}


func _init(grid: Array, land: int, placed: Array[Placed]) -> void:
	_grid = grid
	_placed = placed
	area = BaseLand.area_px(land)
	_start = arrival()
	_size = Vector2i(grid[0].size(), grid.size()) * (World.TILE_SIZE / CELL)
	_land_blocked.resize(_size.x * _size.y)
	for y in _size.y:
		for x in _size.x:
			var at := (Vector2(x, y) + Vector2(0.5, 0.5)) * CELL
			_land_blocked[y * _size.x + x] = int(not area.has_point(at) or _is_water(at))
	_mark(_land_blocked, _table())


## Where you stand when you come home, in world pixels.
static func arrival() -> Vector2:
	return (Vector2(Regions.get_def(Regions.BASE)["start"]) + Vector2(0.5, 0.5)) * World.TILE_SIZE


static func table_at() -> Vector2:
	return arrival() + Vector2(0, -34)


static func _table() -> Rect2:
	var box := PropLibrary.boxes("map_table")[0]
	return Rect2(box.position + table_at(), box.size)


## In front of the door of a building at `at`.
static func door_of(at: Vector2) -> Vector2:
	return at + Vector2(0, 12)


## Where the fences are: position -> true. Leaves out `skip`.
static func fences_of(placed: Array, skip: Placed = null) -> Dictionary:
	var out := {}
	for p: Placed in placed:
		if p.kind == "fence" and p != skip:
			out[p.at] = true
	return out


## What a thing would block. `fences` (see fences_of) are for the rails
## between a fence and the ones right next to it.
static func solids(kind: String, at: Vector2, fences := {}) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for box in PropLibrary.boxes(Placeables.prop_of(kind)):
		out.append(Rect2(box.position + at, box.size))
	if kind == "fence" and not fences.is_empty():
		var right := PropLibrary.boxes("fence_h")[0]
		var up := PropLibrary.boxes("fence_v")[0]
		for from: Vector2 in [at, at - Vector2(16, 0)]:
			if fences.has(at + Vector2(16, 0) if from == at else from):
				out.append(Rect2(right.position + from, right.size))
		for from: Vector2 in [at, at + Vector2(0, 16)]:
			if fences.has(at - Vector2(0, 16) if from == at else from):
				out.append(Rect2(up.position + from, up.size))
	return out


## Why `kind` can't stand at `at`, in a few words ("" = it fits). `skip` is
## the thing being moved, which isn't in its own way.
func problem(kind: String, at: Vector2, skip: Placed = null) -> String:
	if kind == Placeables.PAVING:
		return "Still forest" if not area.has_point(at) else "That's in the water" if _is_water(at) else ""
	var others := _placed.filter(func(p: Placed) -> bool: return p != skip)
	var mine := solids(kind, at, fences_of(others))
	for r in mine:
		if not area.encloses(r):
			return "Still forest"
	for r in mine:
		for corner in [r.position, r.end, Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), r.get_center()]:
			if _is_water(corner):
				return "That's in the water"
		if r.intersects(_table()):
			return "The map table stands here"
		if r.grow(ROOM + 1.0).has_point(_start):
			return "You arrive here"
	for other: Placed in others:
		if other.at.distance_squared_to(at) > 160.0 * 160.0:
			continue
		for theirs in solids(other.kind, other.at):
			# Rails end at the next post, so between fences only posts count.
			for r in mine.slice(0, 1) if kind == "fence" and other.kind == "fence" else mine:
				if r.intersects(theirs):
					return "Something is in the way"
	return _door_problem(kind, at, skip, mine)


## Every door has to stay reachable from the map table.
func _door_problem(kind: String, at: Vector2, skip: Placed, mine: Array[Rect2]) -> String:
	var building := Placeables.is_building(kind)
	var doors := []
	for p in _placed:
		if p != skip and Placeables.is_building(p.kind) and _reaches(_reach_without(skip), door_of(p.at)):
			doors.append(door_of(p.at))
	if doors.is_empty() and not building:
		return ""
	var before := _blocked_without(skip)
	if not building and _stands_alone(before, mine, doors):
		return ""  # nothing near it, so you can always walk around it
	var after := before.duplicate()
	for r in mine:
		_mark(after, r)
	var reach := _flood(after)
	if building and not _reaches(reach, door_of(at)):
		return "The door can't be reached"
	for door in doors:
		if not _reaches(reach, door):
			return "That blocks a door"
	return ""


## The point you can walk to that is closest to `near`, staying `apart` from
## the points in `taken`.
func free_spot(near: Vector2, taken: Array = [], apart := 18.0) -> Vector2:
	var reach := _reach_without(null)
	var ok := func(p: Vector2) -> bool:
		return taken.all(func(t: Vector2) -> bool: return t.distance_to(p) >= apart)
	if _reaches(reach, near) and ok.call(near):
		return near
	var best := _start
	var best_d := INF
	for i in reach.size():
		if reach[i]:
			var p := (Vector2(i % _size.x, i / _size.x) + Vector2(0.5, 0.5)) * CELL
			var d := p.distance_squared_to(near)
			if d < best_d and ok.call(p):
				best_d = d
				best = p
	return best


## Whether you can walk from the map table to `at`.
func can_walk_to(at: Vector2) -> bool:
	return _reaches(_reach_without(null), at)


func _is_water(at: Vector2) -> bool:
	var c := Vector2i((at / World.TILE_SIZE).floor())
	return c.y < 0 or c.y >= _grid.size() or c.x < 0 or c.x >= _grid[0].size() or _grid[c.y][c.x] == World.Tile.WATER


func _blocked_without(skip: Placed) -> PackedByteArray:
	if not _blocked.has(skip):
		var b := _land_blocked.duplicate()
		var others := _placed.filter(func(p: Placed) -> bool: return p != skip)
		var fences := fences_of(others)
		for p: Placed in others:
			for r in solids(p.kind, p.at, fences):
				_mark(b, r)
		_blocked[skip] = b
	return _blocked[skip]


func _reach_without(skip: Placed) -> PackedByteArray:
	if not _reach.has(skip):
		_reach[skip] = _flood(_blocked_without(skip))
	return _reach[skip]


## The squares whose middle is too close to `r` to stand on.
func _squares(r: Rect2) -> Rect2i:
	var wide := r.grow(ROOM)
	var from := Vector2i((wide.position / CELL + Vector2(0.5, 0.5)).floor()).max(Vector2i.ZERO)
	var to := Vector2i((wide.end / CELL - Vector2(0.5, 0.5)).ceil()).min(_size)
	return Rect2i(from, (to - from).max(Vector2i.ZERO))


func _mark(b: PackedByteArray, r: Rect2) -> void:
	var s := _squares(r)
	for y in range(s.position.y, s.end.y):
		for x in range(s.position.x, s.end.x):
			b[y * _size.x + x] = 1


func _stands_alone(b: PackedByteArray, mine: Array[Rect2], doors: Array) -> bool:
	for r in mine:
		var s := _squares(r)
		for door: Vector2 in doors:
			if s.has_point(Vector2i((door / CELL).floor())):
				return false
		s = s.grow(1).intersection(Rect2i(Vector2i.ZERO, _size))
		for y in range(s.position.y, s.end.y):
			for x in range(s.position.x, s.end.x):
				if b[y * _size.x + x]:
					return false
	return true


func _flood(b: PackedByteArray) -> PackedByteArray:
	var seen := PackedByteArray()
	seen.resize(b.size())
	var w := _size.x
	var first := int(_start.y / CELL) * w + int(_start.x / CELL)
	seen[first] = 1
	var stack := PackedInt32Array([first])
	# The map's edge is water, so a step never leaves the array.
	while not stack.is_empty():
		var i := stack[stack.size() - 1]
		stack.resize(stack.size() - 1)
		for n: int in [i - 1, i + 1, i - w, i + w]:
			if not seen[n] and not b[n]:
				seen[n] = 1
				stack.append(n)
	return seen


func _reaches(reach: PackedByteArray, at: Vector2) -> bool:
	var c := Vector2i((at / CELL).floor())
	return Rect2i(Vector2i.ZERO, _size).has_point(c) and reach[c.y * _size.x + c.x] == 1
