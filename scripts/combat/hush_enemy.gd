class_name HushEnemy
extends CharacterBody2D
## A simple Hush enemy: a person taken over by the lavender. The body is
## lavender dust whose rough shape never holds still, with a suffering face
## showing through. For now it only wanders around the spot where it was
## placed; it never attacks and ignores the player.
## It can be hit like anything in the "targets" group (see TrainingDummy),
## and falls apart into dust when its health runs out.
##
## It walks into walls, water and rocks like the player does, but nothing
## walks into it, so it can never block your way or trap you.

signal hit_taken(damage: float, element: String)
signal defeated

## Rows and columns of the sheet: body shapes, and unsteady frames of each.
const BODIES := 3
const FRAMES := 8
## How tall each body stands, for the marks above its head.
const HEIGHTS := [22.0, 28.0, 18.0]
const DUST := Color(0.6, 0.49, 0.83)
## The light of the person inside a special Hush.
const INNER_LIGHT := Color(1.0, 0.86, 0.55)

## Which shape it has (0 hunched, 1 standing, 2 crawling).
@export_range(0, 2) var body := 0
@export var max_health := 12.0
@export var speed := 15.0
## How far from its starting spot it wanders, in world pixels.
@export var roam_radius := 44.0

## A special Hush: a set person who is freed once the Hush around it (the
## "guards" group) are gone. Attacks pass it by. PLACEHOLDER look: a bit
## bigger, and with a warm light shining out of it.
var special := false
var health := 12.0
var hit_radius := 8.0
var stunned_left := 0.0
## Where it started; it always drifts around this point.
var home := Vector2.ZERO
## The spot it's drifting to right now, and the time left before it gives up.
var goal := Vector2.ZERO
var move_left := 0.0
## Time left hanging still before it picks a new spot.
var rest_left := 0.0

var sprite: Sprite2D
## Wet or on fire.
var afflictions: Afflictions
var _marks: Node2D
var _dust: CPUParticles2D
## Knock-back in progress: speed, and time left (see Elements.STEP_TIME).
var _knock := Vector2.ZERO
var _knock_left := 0.0
## Hit reaction: how much of the squash is left (1 = just hit, 0 = none),
## and which way it leans back (-1 left, 1 right).
var squash := 0.0
var _recoil := 0.0
## How long a hit makes it reel before it drifts on.
const STAGGER := 0.45
var _flash := 0.0
var _flash_color := Color.WHITE
var _frame_left := 0.0
var _t := 0.0


func _init() -> void:
	name = "Hush"
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = 0
	collision_mask = Layers.SOLID | Layers.WATER_EDGE
	Look.contact_shadow(self, Vector2(16, 6))
	_dust = _make_dust()
	add_child(_dust)
	sprite = Sprite2D.new()
	sprite.texture = Look.texture("hush")
	sprite.material = Look.standing()
	sprite.hframes = FRAMES
	sprite.vframes = BODIES
	sprite.centered = false
	sprite.offset = Vector2(-14, -29)
	add_child(sprite)
	Look.cast_shadow(self, sprite).steady = true
	Look.reflect(self, sprite)
	Look.block_light(self, Vector2(10, 5), Vector2(0, -2))
	afflictions = Afflictions.new()
	afflictions.sprite = sprite
	add_child(afflictions)
	_marks = Node2D.new()
	_marks.material = Look.plain()
	_marks.draw.connect(_draw_marks)
	add_child(_marks)
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 5.0
	shape.shape = circle
	shape.position = Vector2(0, -3)
	add_child(shape)


## Makes this the special Hush of a place. Call it before adding it.
func make_special() -> void:
	special = true
	body = 1
	roam_radius = 6.0
	var halo := Sprite2D.new()
	halo.name = "Halo"
	halo.texture = Glow.FALLOFF
	halo.material = Look.glowing()
	halo.modulate = Color(INNER_LIGHT, 0.55)
	halo.scale = Vector2(0.5, 0.5)
	halo.position = Vector2(0, -14)
	add_child(halo)
	move_child(halo, 0)


func _ready() -> void:
	add_to_group("special_hush" if special else "targets")
	add_to_group("grass_pushers")
	health = max_health
	home = global_position
	# Everyone starts at a different moment, so a group never moves in step.
	_t = randf() * 10.0
	rest_left = randf() * 1.5
	_show_new_frame()


## Specks of dust that keep crumbling off and hang in the air behind it.
static func _make_dust() -> CPUParticles2D:
	var d := CPUParticles2D.new()
	d.amount = 9
	d.lifetime = 1.3
	d.preprocess = 1.3
	d.local_coords = false
	d.position = Vector2(0, -7)
	d.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	d.emission_rect_extents = Vector2(8, 6)
	d.direction = Vector2(0, -1)
	d.spread = 60.0
	d.gravity = Vector2.ZERO
	d.initial_velocity_min = 2.0
	d.initial_velocity_max = 7.0
	d.scale_amount_min = 1.0
	d.scale_amount_max = 2.0
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	fade.colors = PackedColorArray([Color(DUST, 0.0), Color(DUST, 0.75), Color(DUST.darkened(0.4), 0.0)])
	d.color_ramp = fade
	return d


func hit_center() -> Vector2:
	return global_position + Vector2(0, -9)


## Hit for `damage`, knocked back by `push` (a distance in world pixels:
## the same as the attacker's step forward, over the same time).
func take_hit(damage: float, push: Vector2, element: String) -> void:
	if health <= 0.0:
		return
	health = maxf(0.0, health - damage)
	_knock = push / Elements.STEP_TIME
	_knock_left = Elements.STEP_TIME
	# Visibly reels: squashes flat, leans away from the blow, stops drifting.
	squash = 1.0
	_recoil = signf(push.x) if absf(push.x) > 0.1 else (1.0 if randf() < 0.5 else -1.0)
	rest_left = maxf(rest_left, STAGGER)
	move_left = 0.0
	_flash = 1.0
	_flash_color = Elements.color_of(element)
	if is_inside_tree():
		Fx.number(get_parent(), hit_center() + Vector2(0, -18), damage, _flash_color.lightened(0.45))
		Fx.burst(get_parent(), hit_center(), DUST, 8.0 + damage)
		# Dust blasted out of its back, the way the blow travelled.
		if push != Vector2.ZERO:
			Fx.dirt(get_parent(), hit_center() + push.normalized() * 4.0, push.normalized(), 22.0, 60.0,
				DUST.lightened(0.25))
		get_tree().call_group("camera", "add_trauma", 0.08 + damage * 0.03)
	hit_taken.emit(damage, element)
	if health <= 0.0:
		_fall_apart()
	else:
		afflictions.hit_by(element)
	_marks.queue_redraw()


func ignite() -> void:
	if health > 0.0:
		afflictions.ignite()


func soak() -> void:
	afflictions.soak()


## Hurt by being on fire: costs health, but doesn't push or stagger.
func burn_hurt(damage: float) -> void:
	if health <= 0.0:
		return
	health = maxf(0.0, health - damage)
	_flash = 0.6
	_flash_color = Elements.color_of(Elements.FIRE)
	if is_inside_tree():
		Fx.number(get_parent(), hit_center() + Vector2(0, -18), damage, _flash_color.lightened(0.3))
	if health <= 0.0:
		_fall_apart()
	_marks.queue_redraw()


## Stuns for `seconds` (the longest stun wins).
func stun(seconds: float) -> void:
	stunned_left = maxf(stunned_left, seconds)


func is_stunned() -> bool:
	return stunned_left > 0.0


## The lavender lets go of the person inside a special Hush.
func release() -> void:
	health = 0.0
	_fall_apart()


func _fall_apart() -> void:
	for group in ["targets", "guards", "special_hush"]:
		remove_from_group(group)
	remove_from_group("grass_pushers")
	afflictions.put_out()
	afflictions.set_physics_process(false)
	set_physics_process(false)
	_dust.emitting = false
	defeated.emit()
	if not is_inside_tree():
		return
	for i in 3:
		Fx.burst(get_parent(), global_position + Vector2(i * 5 - 5, -4 - (i % 2) * 7),
			DUST.darkened(i * 0.2), 16.0)
	var tw := create_tween().set_parallel()
	tw.tween_property(sprite, "scale", Vector2(1.5, 0.15), 0.3).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "modulate:a", 0.0, 0.35)
	tw.chain().tween_callback(queue_free)


func _physics_process(delta: float) -> void:
	var knock := _knock if _knock_left > 0.0 else Vector2.ZERO
	_knock_left = maxf(0.0, _knock_left - delta)
	velocity = (Vector2.ZERO if knock != Vector2.ZERO else steer(delta)) + knock
	move_and_slide()
	for i in get_slide_collision_count():
		var other := get_slide_collision(i).get_collider()
		if other is LooseBody and knock != Vector2.ZERO:
			other.shove(knock * 0.6, 20.0)
	if get_slide_collision_count() > 0:
		# Something is in the way: stop here and choose another spot.
		move_left = 0.0


## Decides where to drift, and returns the velocity for it. No physics here,
## so tests can call it directly.
func steer(delta: float) -> Vector2:
	if stunned_left > 0.0:
		stunned_left = maxf(0.0, stunned_left - delta)
		return Vector2.ZERO
	if rest_left > 0.0:
		rest_left -= delta
		if rest_left <= 0.0:
			_choose_goal()
		return Vector2.ZERO
	move_left -= delta
	var to := goal - global_position
	if move_left <= 0.0 or to.length() < 2.0:
		rest_left = randf_range(0.4, 1.8)
		return Vector2.ZERO
	# It surges and sags instead of gliding evenly, and weaves a little.
	var surge := 1.0 + 0.7 * sin(_t * 5.0)
	return to.normalized().rotated(sin(_t * 1.7) * 0.5) * speed * surge


func _choose_goal() -> void:
	goal = home + Vector2.from_angle(randf() * TAU) * roam_radius * sqrt(randf())
	move_left = randf_range(1.5, 4.5)
	# The pictures lead with the left side (the crawler's head is there).
	sprite.flip_h = goal.x > global_position.x


func _process(delta: float) -> void:
	_t += delta
	_frame_left -= delta
	if _frame_left <= 0.0 and health > 0.0:
		_show_new_frame()
	_flash = maxf(0.0, _flash - delta * 6.0)
	squash = maxf(0.0, squash - delta * 3.5)
	# Squash flat and wide, then bounce back past normal before settling.
	if health > 0.0:  # once it falls apart, its own tween takes over
		var wobble := squash * cos((1.0 - squash) * PI * 2.5)
		sprite.scale = Vector2(1.0 + 0.35 * wobble, 1.0 - 0.3 * wobble) * (1.25 if special else 1.0)
		sprite.rotation = _recoil * 0.35 * squash
	var c := _flash_color
	sprite.modulate = Color.WHITE.lerp(Color(c.r * 4.0, c.g * 4.0, c.b * 4.0), _flash)
	_marks.queue_redraw()


## Jumps to another ragged frame after an uneven pause. Never the same frame
## twice, and mostly a neighbouring one, so it shivers and sometimes lurches.
func _show_new_frame() -> void:
	var step: int = [1, 1, 1, -1, 2, 4].pick_random()
	sprite.frame_coords = Vector2i(posmod(sprite.frame_coords.x + step, FRAMES), body)
	_frame_left = randf_range(0.07, 0.2)


func _draw_marks() -> void:
	if health <= 0.0:
		return
	var top: float = -HEIGHTS[body] * (1.25 if special else 1.0) - 5.0
	if is_stunned():
		TargetMarks.stun_stars(_marks, Vector2(0, top + 2.0))
	if health < max_health:
		TargetMarks.health_bar(_marks, Vector2(0, top - 3.0), health / max_health)
