class_name BaseBuilder
extends Node
## Runs the base: puts everything in Progress on the ground, and changes both
## together when you build, move or remove something. The world adds it when
## you're in the base. Building mode (see BuildMode) is how you use it.

const World := preload("res://scripts/world.gd")

var world: World
## Everything placed -> its nodes. The first one is the thing itself.
var nodes := {}
## The forest still around: [{pos, node}].
var _trees: Array[Dictionary] = []
## Flowers and grass, by the tile they grow on.
var _plants := {}
var _border: StaticBody2D
var _people := {}
var _rules: Placement


func setup(w: World) -> void:
	world = w
	add_to_group("base_builder")
	for t in BaseLand.plan_trees(world.grid, Progress.land):
		_trees.append({"pos": t["pos"], "node": world.add_object(t["kind"], t["pos"])})
	for node in world.entities.get_children():
		if node is Prop and PropLibrary.get_def(node.kind).get("plant", false):
			_plants.get_or_add(Vector2i((node.position / World.TILE_SIZE).floor()), []).append(node)
	for p in Progress.placed:
		_add_nodes(p)
	_draw_border()
	_tidy_plants()
	seat_people()


## The rules as things stand now.
func rules() -> Placement:
	if _rules == null:
		_rules = Placement.new(world.grid, Progress.land, Progress.placed)
	return _rules


## Why one of these can't go there now ("" = it can).
func problem(kind: String, at: Vector2) -> String:
	var why := Progress.locked(kind)
	return why if why != "" else rules().problem(kind, at)


## Builds a new thing. Returns why not, or "".
func place(kind: String, at: Vector2) -> String:
	at = Placeables.snap(kind, at)
	var why := problem(kind, at)
	if why != "":
		return why
	if kind == Placeables.PAVING:
		pave(Vector2i((at / World.TILE_SIZE).floor()), true)
		return ""
	var thing := Progress.place(kind, at)
	_changed(thing, at)
	_add_nodes(thing)
	if Placeables.is_building(kind):
		_raise(nodes[thing][0], at)
		_announce_places("%s built" % Placeables.get_def(kind)["name"], kind)
	else:
		_land_softly(nodes[thing][0], at)
	return ""


## Moves a thing. Returns why not, or "".
func move(thing: Placed, at: Vector2) -> String:
	at = Placeables.snap(thing.kind, at)
	var why := rules().problem(thing.kind, at, thing)
	if why != "":
		return why
	var from := thing.at
	_remove_nodes(thing)
	Progress.move(thing, at)
	_changed(thing, from)
	_add_nodes(thing)
	_land_softly(nodes[thing][0], at)
	return ""


## Takes a decoration or ruin away. False for buildings, which stay.
func remove(thing: Placed) -> bool:
	var at := thing.at
	if not Progress.remove(thing):
		return false
	_remove_nodes(thing)
	_changed(thing, at)
	Debris.burst(get_tree(), Debris.STONE if Placeables.is_ruin(thing.kind) or thing.kind == "statue" else Debris.WOOD,
		at, 8, 6.0)
	Sound.play("break", -8.0)
	return true


## Lays paving on a cell, or lifts it. Returns false if it was so already.
func pave(cell: Vector2i, on: bool) -> bool:
	if world.tile_at(cell) == World.Tile.WATER or (world.tile_at(cell) == World.Tile.STONE) == on:
		return false
	Progress.pave(cell, on)
	world.set_tile(cell, World.Tile.STONE if on else World.Tile.GRASS)
	_rules = null
	_tidy_plants()
	Sound.play("step_stone", -6.0)
	return true


## Pays for the next size of land and clears the forest on it.
func clear_forest() -> String:
	var why := Progress.land_locked()
	if why != "":
		return why
	Progress.clear_forest()
	_rules = null
	var still := {}
	for t in BaseLand.plan_trees(world.grid, Progress.land):
		still[t["pos"]] = true
	var view := world.camera.global_position
	var kept: Array[Dictionary] = []
	for t in _trees:
		if still.has(t["pos"]):
			kept.append(t)
			continue
		if view.distance_to(t["pos"]) < 220.0:
			Debris.burst(get_tree(), Debris.LEAVES, t["pos"], 4, 30.0, Vector2.ZERO, 1.2)
		var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(t["node"].sprite, "scale", Vector2(1.2, 0.0), 0.35).set_delay(randf() * 0.4)
		tw.tween_callback(t["node"].queue_free)
	_trees = kept
	_draw_border()
	_tidy_plants()
	Sound.play("rustle")
	Sound.play("boom", -4.0)
	Haptics.pulse(0.8, 0.3)
	world.camera.add_trauma(0.4)
	var size: Dictionary = BaseLand.SIZES[Progress.land]
	_announce_places("Your base is a %s now" % str(size["name"]).to_lower(), size["id"])
	return ""


## The thing whose picture is at `pos` (null = none). The one in front wins.
func thing_at(pos: Vector2) -> Placed:
	var best: Placed = null
	for p in Progress.placed:
		var picture := PropLibrary.picture(Placeables.prop_of(p.kind))
		var box := Rect2(picture.position + p.at, picture.size).grow(2.0)
		if box.has_point(pos) and rules().area.has_point(p.at + Vector2(0, -1)) and (best == null or p.at.y > best.at.y):
			best = p
	return best


## Hides a thing while it is being carried around.
func show_thing(thing: Placed, on: bool) -> void:
	for n: Node2D in nodes.get(thing, []):
		n.visible = on


## Everyone who joined you stands somewhere you can walk to: by the building
## they brought, or else around the map table.
func seat_people() -> void:
	var spots := []
	for i in Progress.people.size():
		var id := Progress.people[i]
		var near: Vector2 = Placement.table_at() + [Vector2(-40, 26), Vector2(44, 22), Vector2(-52, 50)][i % 3]
		for p in Progress.placed:
			if Placeables.get_def(p.kind).get("person", "") == id:
				near = Placement.door_of(p.at) + Vector2(-32, 0)  # out of its shadow
		var at := rules().free_spot(near, spots)
		spots.append(at)
		if not _people.has(id):
			_people[id] = Townsperson.create(Regions.get_def(id)["person"]["look"])
			_people[id].position = at
			world.entities.add_child(_people[id])
		elif _people[id].position != at:
			_people[id].position = at
			_people[id].reset_physics_interpolation()


## Nobody gets stuck in a wall that went up around them.
func free_player() -> void:
	var at: Vector2 = world.player.global_position
	var fences := Placement.fences_of(Progress.placed)
	for p in Progress.placed:
		if p.at.distance_to(at) < 160.0:
			for r in Placement.solids(p.kind, p.at, fences):
				if r.grow(4.5).has_point(at):
					world.player.global_position = rules().free_spot(at)
					world.player.reset_physics_interpolation()
					return


## After any change: new rules, plants hidden or shown again, and the fences
## around `where` and around the thing join up anew.
func _changed(thing: Placed, where: Vector2) -> void:
	_rules = null
	_tidy_plants()
	if thing.kind == "fence":
		for p in Progress.placed:
			if p != thing and p.kind == "fence" and nodes.has(p) \
					and minf(p.at.distance_to(where), p.at.distance_to(thing.at)) <= 16.0:
				_remove_nodes(p)
				_add_nodes(p)


func _add_nodes(thing: Placed) -> void:
	var made: Array[Node2D] = [world.add_object(Placeables.prop_of(thing.kind), thing.at)]
	if thing.kind == "fence":
		for other in Progress.placed:
			if other.kind == "fence" and other.at - thing.at == Vector2(16, 0):
				made.append(world.add_object("fence_h", thing.at))
			elif other.kind == "fence" and other.at - thing.at == Vector2(0, -16):
				made.append(world.add_object("fence_v", thing.at))
	if thing.kind == Placeables.MAKER:
		var spot := Interactable.create("Make decorations", thing.at + Vector2(0, 4), 44.0, 24.0)
		spot.used.connect(func() -> void: world.build_mode.open("bench"))
		world.entities.add_child(spot)
		made.append(spot)
	nodes[thing] = made


func _remove_nodes(thing: Placed) -> void:
	for n: Node in nodes.get(thing, []):
		n.get_parent().remove_child(n)
		n.queue_free()
	nodes.erase(thing)


## No flowers or tall grass on paving, or sticking out of what stands there.
## Only the picture is hidden: the meadow switches the whole plant on and off.
func _tidy_plants() -> void:
	var covered: Array[Rect2] = [Rect2(Placement.table_at() - Vector2(17, 12), Vector2(34, 16))]
	for p in Progress.placed:
		for r in Placement.solids(p.kind, p.at):
			covered.append(r.grow_individual(2, 0, 2, 4))
	for cell: Vector2i in _plants:
		var paved := world.tile_at(cell) == World.Tile.STONE
		for plant: Prop in _plants[cell]:
			plant.sprite.visible = not paved
	for r in covered:
		var last := Vector2i((r.end / World.TILE_SIZE).floor())
		for y in range(int(r.position.y / World.TILE_SIZE), last.y + 1):
			for x in range(int(r.position.x / World.TILE_SIZE), last.x + 1):
				for plant: Prop in _plants.get(Vector2i(x, y), []):
					if r.has_point(plant.position):
						plant.sprite.visible = false


## You can't walk into the forest: a wall along the edge of the open land.
func _draw_border() -> void:
	if _border:
		_border.free()
	_border = StaticBody2D.new()
	_border.name = "Border"
	_border.collision_layer = Layers.SOLID
	var a := BaseLand.area_px(Progress.land)
	const THICK := 32.0
	for r in [Rect2(a.position - Vector2(THICK, THICK), Vector2(a.size.x + THICK * 2, THICK)),
			Rect2(a.position.x - THICK, a.end.y, a.size.x + THICK * 2, THICK),
			Rect2(a.position - Vector2(THICK, 0), Vector2(THICK, a.size.y)),
			Rect2(a.end.x, a.position.y, THICK, a.size.y)]:
		var shape := CollisionShape2D.new()
		var box := RectangleShape2D.new()
		box.size = r.size
		shape.shape = box
		shape.position = r.get_center()
		_border.add_child(shape)
	add_child(_border)


func _announce_places(title: String, opened_by: String) -> void:
	var names := PackedStringArray()
	for id in Regions.ORDER:
		if Regions.get_def(id).get("needs", "") == opened_by:
			names.append(Regions.get_def(id)["name"])
	world.goals.announce(title, "" if names.is_empty() else "%s is now open on the map" % " and ".join(names))


func _land_softly(thing: Node2D, at: Vector2) -> void:
	var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	thing.sprite.scale = Vector2(1.1, 0.8)
	tw.tween_property(thing.sprite, "scale", Vector2.ONE, 0.25).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	Debris.burst(get_tree(), Debris.EARTH, at, 4, 1.0)
	Sound.play("knock", -4.0)
	Haptics.pulse(0.3, 0.08)


## A building shoots up out of the ground in a cloud of dust.
func _raise(house: Node2D, door: Vector2) -> void:
	var picture: Sprite2D = house.sprite
	picture.scale = Vector2(1.15, 0.05)
	var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(picture, "scale", Vector2(0.94, 1.1), 0.28).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(picture, "scale", Vector2.ONE, 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)
	for i in 5:
		Debris.burst(get_tree(), Debris.EARTH, door + Vector2(i * 18 - 36, 2), 7, 3.0, Vector2.ZERO, 1.3)
	Sound.play("boom")
	Sound.play("break", -4.0)
	Haptics.pulse(0.8, 0.25)
	world.camera.add_trauma(0.45)
