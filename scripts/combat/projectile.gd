class_name Projectile
extends Node2D
## An element attack flying forward: a thrown boulder, a small thrown rock,
## a ball of water or a ball of fire. Moves in a straight line, hits the
## first target it touches, and stops after its range. A thrown boulder
## lands and lies there again; a small rock crumbles.

signal landed(position: Vector2)

var element := Elements.WATER
## The move this came from (e.g. "earth" for a boulder, "earth_pebble").
var move := Elements.WATER
var velocity := Vector2.ZERO
var damage := 1.0
var push := 0.0
var radius := 5.0
## Seconds a hit target is stunned (0 = no stun).
var stun := 0.0
var max_distance := 120.0
var color := Color.WHITE
## Seconds the projectile hangs in place, rising, before it flies (a
## boulder lifting off the ground).
var lift_time := 0.0
## Optional Callable(pos) -> bool, true where a boulder can rest (dry land).
var can_land: Callable

var traveled := 0.0
var done := false
var _trail: Array[Vector2] = []
var _t := 0.0
var _rock: Sprite2D


## Makes a projectile for move `move_name` flying along `dir` from `pos`.
static func create(move_name: String, pos: Vector2, dir: Vector2) -> Projectile:
	var s := Elements.stats(move_name)
	var p := Projectile.new()
	p.move = move_name
	p.element = Elements.element_of(move_name)
	p.position = pos
	p.velocity = dir.normalized() * s["speed"]
	p.damage = s["damage"]
	p.push = s["step"]
	p.radius = s["radius"]
	p.max_distance = s["range"]
	p.color = s["color"]
	p.stun = s.get("stun", 0.0)
	p.z_index = 5
	if move_name in [Elements.EARTH, Elements.EARTH_PEBBLE]:
		p._rock = Sprite2D.new()
		p._rock.texture = preload("res://art/rock.png") if move_name == Elements.EARTH \
			else preload("res://art/rock_small.png")
		p.add_child(p._rock)
	return p


## Swaps the flying rock's picture (e.g. a bigger rock).
func set_rock_texture(tex: Texture2D) -> void:
	if _rock:
		_rock.texture = tex


func _physics_process(delta: float) -> void:
	step(delta, get_tree().get_nodes_in_group("targets"))


## Moves one step and checks for hits. Separate from _physics_process so
## tests can drive it.
func step(delta: float, targets: Array) -> void:
	if done:
		return
	_t += delta
	if _t < lift_time:
		if _rock:
			# Rises out of the ground (starting half buried), then hangs.
			var k := minf(1.0, _t / (lift_time * 0.6))
			_rock.position = Vector2(0, 2.0 - 16.0 * k + 8.0 * (1.0 - k))
			_rock.rotation = sin(_t * 60.0) * 0.06  # strains free of the ground
		queue_redraw()
		return
	var step_move := velocity * delta
	position += step_move
	traveled += step_move.length()
	_trail.push_front(position)
	if _trail.size() > 7:
		_trail.pop_back()
	if _rock:
		# Thrown in an arc: up, then down to where it lands.
		var k := clampf(traveled / max_distance, 0.0, 1.0)
		var arc := 14.0 if move == Elements.EARTH else 6.0
		var lift := 10.0 * (1.0 - k) if lift_time > 0.0 else 0.0
		_rock.position = Vector2(0, -sin(k * PI) * arc - 6.0 - lift)
		_rock.rotation += delta * 3.0 * signf(velocity.x + 0.01)
	for t in targets:
		if not is_instance_valid(t):
			continue
		if position.distance_to(t.hit_center()) <= radius + t.hit_radius:
			t.take_hit(damage, velocity.normalized() * push, element)
			if is_inside_tree():
				Fx.impact(get_tree(), damage, velocity.normalized(), element)
			if stun > 0.0 and t.has_method("stun"):
				t.stun(stun)
			_finish(true)
			return
	if traveled >= max_distance:
		_finish(false)
		return
	queue_redraw()


func _finish(hit_something: bool) -> void:
	done = true
	var land_at := position
	if move == Elements.EARTH:
		# Rolls on a little past whatever it hit, and rests on dry land.
		var back := -velocity.normalized()
		if hit_something:
			land_at -= back * 18.0
		var tries := 0
		while can_land.is_valid() and not can_land.call(land_at) and tries < 20:
			land_at += back * 6.0
			tries += 1
		landed.emit(land_at)
	if is_inside_tree():
		Fx.burst(get_parent(), position, color, 9.0)
		if move == Elements.EARTH:
			get_tree().call_group("camera", "add_trauma", 0.2)
		queue_free()


func _draw() -> void:
	if _rock:
		# Only a shadow on the ground under the flying rock.
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.45))
		draw_circle(Vector2.ZERO, 8.0 if move == Elements.EARTH else 4.0, Color(0.12, 0.06, 0.2, 0.3))
		draw_set_transform(Vector2.ZERO)
		return
	for i in _trail.size():
		var k := 1.0 - float(i) / _trail.size()
		var c := color
		c.a = 0.5 * k
		draw_circle(_trail[i] - position, radius * 0.8 * k, c)
	var core := color.lightened(0.5)
	if element == Elements.FIRE:
		var flick := 1.0 + sin(_t * 40.0) * 0.15
		draw_circle(Vector2.ZERO, radius * 1.2 * flick, Color(1.0, 0.35, 0.15, 0.9))
		draw_circle(Vector2.ZERO, radius * 0.8 * flick, color)
		draw_circle(Vector2.ZERO, radius * 0.4, Color(1.0, 0.95, 0.7))
	else:
		draw_circle(Vector2.ZERO, radius, color)
		draw_circle(Vector2(-1, -1), radius * 0.45, core)
