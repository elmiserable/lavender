class_name BaseBuilder
extends Node
## Runs the base: the building spots, putting up buildings, and what changes
## around them. The world adds it when you're in the base.

const World := preload("res://scripts/world.gd")

var world: World
## Spots that are still empty: building -> the nodes standing there.
var plots := {}


func setup(w: World) -> void:
	world = w
	for b in Buildings.ORDER:
		if Progress.has_found(Buildings.DATA[b]["person"]):
			_add_person(b)
		if b in Progress.built:
			_place(b)
		else:
			_add_plot(b)


## Where a building's door is, in world pixels.
static func door_of(b: String) -> Vector2:
	return (Vector2(Buildings.DATA[b]["at"]) + Vector2(0.5, 0.0)) * World.TILE_SIZE


## Whoever joined you waits next to the building they bring.
func _add_person(b: String) -> void:
	var p := Townsperson.create(Regions.get_def(Buildings.DATA[b]["person"])["person"]["look"])
	p.position = door_of(b) + Vector2(34, 16)
	world.entities.add_child(p)


func _add_plot(b: String) -> void:
	var at := door_of(b)
	var ground := world.add_object("plot", at)
	var sign_post := world.add_object("plot_sign", at + Vector2(-26, 8))
	var spot := Interactable.create("", at + Vector2(0, 6), 34.0, 46.0)
	spot.describe = plot_text.bind(b)
	spot.usable = Progress.can_build.bind(b)
	spot.used.connect(_on_plot_used.bind(b))
	world.entities.add_child(spot)
	plots[b] = [ground, sign_post, spot]


## What the prompt at an empty spot says.
static func plot_text(b: String) -> String:
	var def: Dictionary = Buildings.DATA[b]
	if not Progress.has_found(def["person"]):
		return "%s: first find the person in the %s" % [def["name"], Regions.get_def(def["person"])["name"]]
	if not Progress.can_afford(b):
		return "%s: still needs %s" % [def["name"], Buildings.missing_text(b)]
	return "Build %s (%s)" % [str(def["name"]).to_lower(), Buildings.cost_text(b)]


func _on_plot_used(b: String) -> void:
	if not Progress.build(b):
		return
	for node: Node in plots[b]:
		node.queue_free()
	plots.erase(b)
	var house := _place(b)
	world.repaint(RegionLayout.make_grid(Regions.BASE, Progress.built))
	_step_aside(b)
	_raise(house, b)


func _place(b: String) -> Node2D:
	var house := world.add_object(Buildings.DATA[b]["prop"], door_of(b))
	for c: Vector2i in Buildings.DATA[b]["lamps"]:
		world.add_object("lamp", (Vector2(c) + Vector2(0.5, 0.9)) * World.TILE_SIZE)
	return house


## Whoever stands where the walls go up ends up in front of the door.
func _step_aside(b: String) -> void:
	var walls: Array = PropLibrary.get_def(Buildings.DATA[b]["prop"])["solid_rect"]
	var door := door_of(b)
	var box := Rect2(door + Vector2(walls[0], walls[1]), Vector2(walls[2], walls[3])).grow(6.0)
	if box.has_point(world.player.global_position):
		world.player.global_position.y = door.y + 12.0
		world.player.reset_physics_interpolation()


## The building shoots up out of the ground in a cloud of dust.
func _raise(house: Node2D, b: String) -> void:
	var picture: Sprite2D = house.sprite
	picture.scale = Vector2(1.15, 0.05)
	var tw := create_tween()
	tw.tween_property(picture, "scale", Vector2(0.94, 1.1), 0.28).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(picture, "scale", Vector2.ONE, 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)
	var door := door_of(b)
	for i in 5:
		Debris.burst(get_tree(), Debris.EARTH, door + Vector2(i * 18 - 36, 2), 7, 3.0, Vector2.ZERO, 1.3)
	Sound.play("boom")
	Sound.play("break", -4.0)
	Haptics.pulse(0.8, 0.25)
	world.camera.add_trauma(0.45)
	var opened := Buildings.opens(b)
	world.goals.announce("%s built" % Buildings.DATA[b]["name"],
		"%s is now open on the map" % Regions.get_def(opened)["name"] if opened != "" else "Everything here is built")
