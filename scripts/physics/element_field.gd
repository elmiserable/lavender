class_name ElementField
extends Node2D
## What the elements do to the ground: grass catches fire and the fire
## spreads, water runs out into puddles and puts fires out, and burnt ground
## slowly recovers (the world itself never changes for good).
##
## The map is divided into small cells. Each remembers how long it still
## burns, how wet it is and how scorched. Every tenth of a second the rules in
## tick() run on the cells where something is going on; the rest cost nothing.
##
## Rules:
##   - Only grass burns. Wet or freshly burnt ground doesn't.
##   - A fire has a limited reach (it passes on a little less than it has),
##     so it always dies out. Inside wind it travels much further downwind.
##   - A lot of water in one spot flows out to its neighbours, then dries.
##   - Water on fire makes steam; earth thrown on fire smothers it.
##   - Burning grass is a real fire: fire attacks work next to it.
##
## All numbers are first guesses to be tuned by playing.

const CELL := 8
const TICK := 0.1
## Seconds a patch of grass burns.
const BURN_MIN := 1.4
const BURN_MAX := 2.4
## Chance per tick that a burning cell lights a given neighbour.
const SPREAD := 0.13
## Seconds until burnt ground has fully recovered.
const RECOVER := 28.0
## Water above this in one cell runs over into its neighbours.
const FULL := 0.45
const DRY_PER_SECOND := 0.035
## Wetter than this doesn't burn.
const DAMP := 0.12
const MAX_BURNING := 130
const MAX_FLAMES := 48
const SIDES := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

var cells := Vector2i.ZERO
## Per cell: seconds left to burn, how far it may still spread, wetness (0
## and up), scorch (0 to 1).
var burning := {}
var _reach := {}
var wet := {}
var scorch := {}

var _world: Node
## Cells grass grows on.
var _grass := {}
var _tick_left := TICK
var _hurt_left := 0.0
var _picture: Image
var _texture: ImageTexture
var _drawn := {}
var _flames: Array[Sprite2D] = []
var _flame_home: Node2D
var _glows: Array[Glow] = []
## Light -> the middle of the flames it belongs to.
var _glow_goals := {}


## The map's field, or null (in tests, or before the world is built).
static func of(tree: SceneTree) -> ElementField:
	return tree.get_first_node_in_group("element_field") if tree else null


## `world` answers tile_at(); `size` is the map size in pixels; flames are
## added to `flame_home` so they sort with everything else standing around.
func setup(world: Node, size: Vector2i, grass_kind: int, flame_home: Node2D) -> void:
	_world = world
	_flame_home = flame_home
	cells = size / CELL
	for y in cells.y:
		for x in cells.x:
			if world.tile_at(Vector2i(x, y) * CELL / DualGrid.TILE) == grass_kind:
				_grass[Vector2i(x, y)] = true
	_picture = Image.create(cells.x, cells.y, false, Image.FORMAT_RGB8)
	_texture = ImageTexture.create_from_image(_picture)
	RenderingServer.global_shader_parameter_set("field_map", _texture)
	RenderingServer.global_shader_parameter_set("field_size", Vector2(size))


func _ready() -> void:
	add_to_group("element_field")


func cell_at(pos: Vector2) -> Vector2i:
	return Vector2i((pos / CELL).floor())


func center_of(cell: Vector2i) -> Vector2:
	return (Vector2(cell) + Vector2(0.5, 0.5)) * CELL


func is_burning(pos: Vector2) -> bool:
	return burning.has(cell_at(pos))


func wetness(pos: Vector2) -> float:
	return wet.get(cell_at(pos), 0.0)


# --- What attacks can do ---

## Sets grass at `pos` on fire. `reach` is how many cells it can spread.
func ignite(pos: Vector2, reach := 3) -> bool:
	return _light(cell_at(pos), reach)


func _light(cell: Vector2i, reach: int) -> bool:
	if burning.has(cell) or burning.size() >= MAX_BURNING or not _grass.has(cell):
		return false
	if wet.get(cell, 0.0) > DAMP or scorch.get(cell, 0.0) > 0.35:
		return false
	burning[cell] = randf_range(BURN_MIN, BURN_MAX)
	_reach[cell] = reach
	if is_inside_tree():
		get_tree().call_group("meadow", "burn", cell)
	return true


## Pours `amount` of water on the ground at `pos` (1 = a good splash).
func splash(pos: Vector2, amount := 1.0) -> void:
	var c := cell_at(pos)
	if _is_water(c):
		return
	wet[c] = minf(3.0, wet.get(c, 0.0) + amount)
	for d in SIDES:
		_dampen(c + d, amount * 0.35)
	_dampen(c, 0.0)


func _dampen(c: Vector2i, amount: float) -> void:
	if _is_water(c):
		return
	wet[c] = minf(3.0, wet.get(c, 0.0) + amount)
	if burning.has(c) and wet[c] > DAMP:
		_put_out(c)
		_steam(center_of(c), 3)


## Covers fires within `radius` with earth. Returns how many cells went out.
func smother(pos: Vector2, radius: float) -> int:
	var n := 0
	for c in burning.keys():
		if center_of(c).distance_to(pos) <= radius:
			_put_out(c)
			if is_inside_tree():
				Debris.burst(get_tree(), Debris.SMOKE, center_of(c), 1)
			n += 1
	return n


## A gust from `start`: fans the flames it passes over onward along `dir`.
func fan(start: Vector2, dir: Vector2, reach: float, arc: float) -> void:
	for c in burning.keys():
		if not Aim.in_cone(start, dir, center_of(c), reach, arc, CELL):
			continue
		_reach[c] = maxi(_reach[c], 2) + 1
		for i in [1, 2, 3]:
			if randf() < 0.75:
				_light(cell_at(center_of(c) + dir.rotated(randf_range(-0.3, 0.3)) * CELL * i), _reach[c] - 1)
		if is_inside_tree():
			Debris.burst(get_tree(), Debris.EMBERS, center_of(c), 2, 4.0, dir * 60.0)


func _put_out(c: Vector2i) -> void:
	burning.erase(c)
	_reach.erase(c)
	scorch[c] = maxf(scorch.get(c, 0.0), 0.5)


func _steam(at: Vector2, amount: int) -> void:
	if is_inside_tree():
		Debris.burst(get_tree(), Debris.STEAM, at, amount)
		Sound.play_at("steam", at, -6.0, 0.15)


func _is_water(c: Vector2i) -> bool:
	return not _world or not _world.is_open_ground(center_of(c))


# --- Time passing ---

func _physics_process(delta: float) -> void:
	_tick_left -= delta
	if _tick_left <= 0.0:
		_tick_left += TICK
		tick(TICK)
		_show()
	for i in _flames.size():
		if _flames[i].visible:
			_flames[i].frame = int(Time.get_ticks_msec() / 90.0 + i * 1.7) % 4
	for glow in _glows:
		glow.position = glow.position.lerp(_glow_goals[glow], 1.0 - exp(-6.0 * delta))


## One step of all the rules.
func tick(delta: float) -> void:
	_spread_fire(delta)
	_flow(delta)
	for c in scorch.keys():
		if burning.has(c):
			continue
		var before: float = scorch[c]
		scorch[c] = before - delta / RECOVER
		if before >= 0.35 and scorch[c] < 0.35 and is_inside_tree():
			get_tree().call_group("meadow", "regrow", c)
		if scorch[c] <= 0.0:
			scorch.erase(c)
	_hurt_left -= delta
	if _hurt_left <= 0.0 and is_inside_tree():
		_hurt_left = 0.3
		_touch_targets()


func _spread_fire(delta: float) -> void:
	for c in burning.keys():
		if not burning.has(c):
			continue
		burning[c] -= delta
		var reach: int = _reach[c]
		var blow := _wind_at(center_of(c))
		for d: Vector2i in SIDES:
			var downwind := blow.dot(Vector2(d))
			var chance := SPREAD * (1.0 + clampf(downwind, -0.8, 1.5))
			if is_inside_tree() and _has_plants(c + d):
				chance *= 1.5
			# Riding the wind costs a fire only some of its reach.
			var left := reach if downwind > 0.6 and randf() < 0.6 else reach - 1
			if left >= 0 and randf() < chance:
				_light(c + d, left)
		if burning[c] <= 0.0:
			_put_out(c)
			scorch[c] = 1.0
			if is_inside_tree() and randf() < 0.35:
				Debris.burst(get_tree(), Debris.SMOKE, center_of(c), 1)
		elif is_inside_tree() and randf() < 0.05:
			Debris.burst(get_tree(), Debris.EMBERS, center_of(c), 1)


func _flow(delta: float) -> void:
	for c in wet.keys():
		var w: float = wet[c]
		if w > FULL:
			for d: Vector2i in SIDES:
				var n: Vector2i = c + d
				if _is_water(n):
					continue
				var drop: float = (w - float(wet.get(n, 0.0))) * 0.16
				if drop > 0.01:
					_dampen(n, drop)
					w -= drop
		w -= DRY_PER_SECOND * delta
		if w <= 0.0:
			wet.erase(c)
		else:
			wet[c] = w


func _has_plants(c: Vector2i) -> bool:
	var m := get_tree().get_first_node_in_group("meadow")
	return m != null and m.has_plants(c)


func _wind_at(pos: Vector2) -> Vector2:
	if is_inside_tree():
		for z in get_tree().get_nodes_in_group("wind_zones"):
			if z.contains(pos):
				return z.wind_dir.normalized() * 1.4
	return Vector2.ZERO


## Whoever stands in fire catches fire, whoever stands in a puddle gets wet.
func _touch_targets() -> void:
	if burning.is_empty() and wet.is_empty():
		return
	for group in ["targets", "loose"]:
		for t in get_tree().get_nodes_in_group(group):
			var c := cell_at(t.global_position)
			if burning.has(c) and t.has_method("ignite"):
				t.ignite()
			if wet.get(c, 0.0) > FULL and t.has_method("soak"):
				t.soak()


# --- Showing it ---

func _show() -> void:
	var now := {}
	for d in [burning, wet, scorch]:
		for c in d:
			now[c] = true
	if now.is_empty() and _drawn.is_empty():
		return
	for c in _drawn:
		if not now.has(c):
			_picture.set_pixelv(c, Color.BLACK)
	for c: Vector2i in now:
		if c.x >= 0 and c.y >= 0 and c.x < cells.x and c.y < cells.y:
			_picture.set_pixelv(c, Color(clampf(burning.get(c, 0.0), 0.0, 1.0),
				clampf(wet.get(c, 0.0), 0.0, 1.0), clampf(scorch.get(c, 0.0), 0.0, 1.0)))
	_drawn = now
	_texture.update(_picture)
	_place_flames()


func _place_flames() -> void:
	if _flame_home == null:
		return
	var i := 0
	var groups: Array = []  # [sum of positions, count] for the lights
	for c in burning:
		var mix := posmod((c.x * 73856093) ^ (c.y * 19349663), 97)
		var at := center_of(c) + Vector2(mix % 7 - 3, mix % 5 - 1)
		# Not every cell gets a flame: gaps look more like fire than a wall.
		if i < MAX_FLAMES and (mix % 5 < 3 or burning.size() < 4):
			var f := _flame(i)
			if not f.visible or f.position != at:
				f.position = at
				f.visible = true
				f.reset_physics_interpolation()
				f.add_to_group("fire_sources")
			f.flip_h = mix % 2 == 0
			var tall := (0.7 + (mix % 4) * 0.16) * clampf(burning[c] * 1.3, 0.5, 1.0)
			f.scale = Vector2(0.8 + (mix % 3) * 0.15, tall)
			i += 1
		var joined := false
		for g in groups:
			if (g[0] / g[1]).distance_to(at) < 34.0:
				g[0] += at
				g[1] += 1
				joined = true
				break
		if not joined and groups.size() < 4:
			groups.append([at, 1])
	for j in range(i, _flames.size()):
		if _flames[j].visible:
			_flames[j].visible = false
			_flames[j].remove_from_group("fire_sources")
	_place_glows(groups)


func _flame(i: int) -> Sprite2D:
	while _flames.size() <= i:
		var f := Sprite2D.new()
		f.texture = preload("res://art/flame.png")
		f.hframes = 4
		f.centered = false
		f.offset = Vector2(-5, -13)
		f.material = Look.plain()
		f.visible = false
		_flame_home.add_child(f)
		_flames.append(f)
	return _flames[i]


## One light for each cluster of flames, stronger for bigger fires. Each light
## stays with the cluster nearest to it and glides along as that spreads, so
## its shadows move smoothly.
func _place_glows(groups: Array) -> void:
	var free_glows := _glows.duplicate()
	for g in groups:
		var at: Vector2 = g[0] / g[1]
		var glow: Glow = null
		for other: Glow in free_glows:
			if glow == null or _glow_goals[other].distance_to(at) < _glow_goals[glow].distance_to(at):
				glow = other
		if glow:
			free_glows.erase(glow)
		else:
			glow = Glow.burn(self, 62.0, 0.8)
			if glow == null:
				continue
			glow.position = at
			glow.reset_physics_interpolation()
			_glows.append(glow)
		_glow_goals[glow] = at
		glow._full_energy = clampf(0.6 + g[1] * 0.07, 0.6, 1.6)
		glow.set_radius(minf(62.0 + g[1] * 2.5, 112.0))
	for glow: Glow in free_glows:
		_glows.erase(glow)
		_glow_goals.erase(glow)
		glow.queue_free()
