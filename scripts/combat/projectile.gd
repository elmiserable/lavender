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

## How high it flies above the ground; what it can bump into is checked down
## there, at foot level.
var height := 12.0
## A combo finisher: leaves a bigger mark where it lands.
var strong := false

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
	p.material = Look.plain()
	if move_name in [Elements.EARTH, Elements.EARTH_PEBBLE]:
		p._rock = Sprite2D.new()
		p._rock.texture = preload("res://art/rock.png") if move_name == Elements.EARTH \
			else preload("res://art/rock_small.png")
		p._rock.material = Look.standing()
		p.add_child(p._rock)
		p.height = 8.0
	return p


## Swaps the flying rock's picture (e.g. a bigger rock).
func set_rock_texture(tex: Texture2D) -> void:
	if _rock:
		_rock.texture = tex


func _ready() -> void:
	if element == Elements.FIRE:
		Glow.burn(self, 60.0, 1.1, 0.25, Vector2(0, height))
	elif element == Elements.WATER:
		Glow.carry(self, Color(0.45, 0.75, 1.0), 40.0, 0.45, 0.0)


func _physics_process(delta: float) -> void:
	if not done and _t >= lift_time and (_touch_gatherable() or _bump(position, position + velocity * delta)):
		return
	if not done and _t >= lift_time:
		_leave_trail(delta)
	step(delta, get_tree().get_nodes_in_group("targets"))


## Fire drops sparks, water drips, and both leave rings when crossing water.
func _leave_trail(delta: float) -> void:
	if _rock == null and randf() < delta * 26.0:
		var spot := position + Vector2(0, height)
		Debris.burst(get_tree(), Debris.EMBERS if element == Elements.FIRE else Debris.WATER,
			spot, 1, height, velocity * 0.15, 0.3)


## Things to gather are hit where you see them, not only at their foot.
## True if that ended this one.
func _touch_gatherable() -> bool:
	for g in get_tree().get_nodes_in_group("gather"):
		if position.distance_to(g.hit_center()) <= radius + g.hit_radius:
			var dir := velocity.normalized()
			if _strike(g, dir) and move == Elements.EARTH:
				return false  # a boulder smashes right through
			Fx.impact(get_tree(), damage * 0.6, dir, element)
			_finish(false)
			return true
	return false


## Does to a loose thing or a source what this element does. True if it broke.
func _strike(other: Node2D, dir: Vector2) -> bool:
	if other is ResourceSource:
		return other.work(element, damage, dir)
	other.shove(dir * (150.0 if move == Elements.EARTH else 80.0), 40.0)
	if element == Elements.FIRE:
		other.ignite()
	elif element == Elements.WATER:
		other.soak()
	return other.hurt(damage, dir, element)


## Trees, walls and crates stop what flies into them. True if this one ended.
func _bump(from: Vector2, to: Vector2) -> bool:
	var down := Vector2(0, height)
	var q := PhysicsRayQueryParameters2D.create(from + down, to + down + velocity.normalized() * 3.0, Layers.SOLID)
	var player := get_tree().get_first_node_in_group("player") as CollisionObject2D
	if player:
		q.exclude = [player.get_rid()]
	var hit := get_world_2d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return false
	var other: Node = hit["collider"]
	if other.is_queued_for_deletion():
		return false  # broken a moment ago
	if other.get_parent().is_in_group("targets"):
		return false  # those are hit by touching their body, see step()
	if element == Elements.FIRE and other.get_parent() is Campfire and other.get_parent().is_lit():
		return false  # fire flies through fire, so you can shoot from behind one
	var dir := velocity.normalized()
	var thing := other.get_parent()
	if other is LooseBody or thing is ResourceSource:
		if _strike(other if other is LooseBody else thing, dir) and move == Elements.EARTH:
			return false  # a boulder smashes right through
	if thing.has_method("rustle"):
		thing.rustle(dir, 0.6 + damage * 0.12)
	if element == Elements.FIRE and thing.has_method("ignite"):
		thing.ignite()
	elif element == Elements.WATER and thing.has_method("soak"):
		thing.soak()
	position = hit["position"] - down - dir * 4.0
	Fx.impact(get_tree(), damage * 0.6, dir, element)
	_finish(false)
	return true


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
		var ground := position + Vector2(0, height)
		if element == Elements.FIRE:
			var blaze := Glow.flash(get_parent(), position, Color(1.0, 0.6, 0.3), 80.0, 1.6, 0.35)
			if blaze:
				blaze.make_fire(Vector2(0, height))
			Sound.play_at("ignite", ground, -5.0)
		elif element == Elements.WATER:
			Glow.flash(get_parent(), position, Color(0.5, 0.8, 1.0), 54.0, 0.7, 0.25)
			Sound.play_at("splash", ground, -6.0)
		Forces.land(get_tree(), element, ground, strong)
		if move == Elements.EARTH:
			get_tree().call_group("camera", "add_trauma", 0.2)
			Debris.burst(get_tree(), Debris.STONE, ground, 6, 6.0)
			Haptics.pulse(0.5, 0.14)
		queue_free()


func _draw() -> void:
	if _rock:
		# Only a shadow on the ground under the flying rock.
		draw_set_transform(Vector2(0, height), 0.0, Vector2(1.0, 0.45))
		draw_circle(Vector2.ZERO, 8.0 if move == Elements.EARTH else 4.0, Color(0.12, 0.06, 0.2, 0.3))
		draw_set_transform(Vector2.ZERO)
		return
	for i in _trail.size():
		var k := 1.0 - float(i) / _trail.size()
		var c := color
		c.a = 0.5 * k
		Fx.disc(self, _trail[i] - position, radius * 0.8 * k, c)
	if element == Elements.FIRE:
		# A ragged ball: tongues of flame licking backward around a hot core.
		var back := -velocity.normalized()
		var flick := 1.0 + sin(_t * 40.0) * 0.12
		for i in 3:
			var side := back.orthogonal() * (i - 1) * radius * 0.6
			var lick := radius * (0.7 + 0.5 * absf(sin(_t * 23.0 + i * 2.1)))
			Fx.disc(self, side + back * lick, radius * 0.55, Color("#e2662f"))
		Fx.disc(self, Vector2.ZERO, radius * 1.1 * flick, Color("#e2662f"))
		Fx.disc(self, -back, radius * 0.8 * flick, Color("#f0a850"))
		Fx.disc(self, -back * 1.5, radius * 0.45, Color("#ffe3a0"))
	else:
		# A wobbling blob of water with a rim, a highlight and a dark belly.
		var wob := sin(_t * 26.0) * 0.8
		Fx.disc(self, Vector2.ZERO, radius + 0.6, Color("#2c5f99"))
		Fx.disc(self, Vector2(0, -0.6), radius - 0.4 + wob * 0.3, Color("#62afd2"))
		Fx.disc(self, Vector2(-1.4, -1.8 + wob * 0.4), radius * 0.4, Color("#c9f0f0"))
