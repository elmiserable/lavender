class_name Glow
extends PointLight2D
## A light from a fire, a spell or an impact. Lights up the ground and the
## side of things that faces it. There's a limit to how many shine at once
## (Quality.max_lights); extra ones are simply skipped.
##
## Fires also throw shadows, but only the few biggest on screen at once
## (Quality.max_fire_shadows). Shadows belong on the ground only, so a fire
## that throws them hands its ground light over to a second light, _ground.

const FALLOFF := preload("res://art/light.png")

const FIRE := Color(1.0, 0.5, 0.18)
const SHADOW_DARKNESS := 0.95
## Fires with shadows light the ground a bit more, so the shadows stand out
## against the daylight.
const GROUND_BOOST := 1.5
## Seconds for a fire's shadows to come and go, so they never pop.
const SHADOW_FADE := 0.15
## A fire that has shadows keeps them until another is this much bigger.
const KEEP := 1.3

static var _shining := 0
static var _fires: Array[Glow] = []
static var _picked_on := -1

## Seconds left; below zero it shines until it's removed.
var life := -1.0
var _full_life := 1.0
var _full_energy := 1.0
## How much it flickers (0 = steady).
var flicker := 0.0
var _t := randf() * 10.0
var _counted := false
## True for fires, which may throw shadows.
var is_fire := false
## Where the fire is above the ground, seen from this light.
var _foot := Vector2.ZERO
var _wants_shadow := false
## 0 = no shadows, 1 = fully there.
var _shadow := 0.0
var _ground: PointLight2D


static func _make(color_: Color, radius: float, energy_: float) -> Glow:
	var g := Glow.new()
	g.texture = FALLOFF
	g.color = color_
	g.texture_scale = radius / 64.0
	g.energy = energy_
	g._full_energy = energy_
	g.height = 14.0
	g.range_item_cull_mask = Look.LIT_STANDING | Look.LIT_GROUND
	return g


## A burst of light that fades out in `seconds`. Returns null if skipped.
static func flash(parent: Node, at: Vector2, color_: Color, radius := 46.0, energy_ := 1.0,
		seconds := 0.25) -> Glow:
	if _shining >= Quality.max_lights:
		return null
	var g := _make(color_, radius, energy_)
	g.life = seconds
	g._full_life = seconds
	g.position = at
	parent.add_child(g)
	return g


## A steady light carried by `owner_node`. Returns null if skipped.
static func carry(owner_node: Node2D, color_: Color, radius := 46.0, energy_ := 0.9,
		flicker_ := 0.15) -> Glow:
	if _shining >= Quality.max_lights:
		return null
	var g := _make(color_, radius, energy_)
	g.flicker = flicker_
	owner_node.add_child(g)
	return g


## A fire carried by `owner_node`; its shadows start at `foot`, the spot on
## the ground below it. Returns null if skipped.
static func burn(owner_node: Node2D, radius: float, energy_: float, flicker_ := 0.3,
		foot := Vector2.ZERO) -> Glow:
	var g := carry(owner_node, FIRE, radius, energy_, flicker_)
	if g:
		g.make_fire(foot)
	return g


## Lets this light throw shadows if it's among the biggest.
func make_fire(foot := Vector2.ZERO) -> void:
	is_fire = true
	_foot = foot
	_fires.append(self)


## Changes how far it reaches, in world pixels.
func set_radius(radius: float) -> void:
	texture_scale = radius / 64.0
	if _ground:
		_ground.texture_scale = texture_scale


func throws_shadows() -> bool:
	return _ground != null


## How big a fire looks: brighter and wider counts for more.
func size_now() -> float:
	var fade := life / _full_life if life >= 0.0 else 1.0
	return _full_energy * texture_scale * fade


## Decides which fires throw shadows: the biggest ones inside `view`.
static func pick_shadows(view: Rect2) -> void:
	var seen: Array[Glow] = []
	for g in _fires:
		g._wants_shadow = false
		if view.grow(g.texture_scale * 64.0).has_point(g.global_position):
			seen.append(g)
	seen.sort_custom(func(a: Glow, b: Glow) -> bool: return a._rank() > b._rank())
	for g in seen.slice(0, Quality.max_fire_shadows):
		g._wants_shadow = true


func _rank() -> float:
	return size_now() * (KEEP if throws_shadows() else 1.0)


static func shadow_count() -> int:
	return _fires.filter(func(g: Glow) -> bool: return g.throws_shadows()).size()


## Fades the shadows in or out, and keeps the ground light like this one.
func _update_shadow(delta: float) -> void:
	if _wants_shadow and _ground == null and shadow_count() < Quality.max_fire_shadows:
		_ground = PointLight2D.new()
		_ground.texture = texture
		_ground.texture_scale = texture_scale
		_ground.color = color
		_ground.height = height
		_ground.range_item_cull_mask = Look.LIT_GROUND
		_ground.shadow_enabled = true
		_ground.shadow_filter = Light2D.SHADOW_FILTER_PCF5
		_ground.shadow_filter_smooth = 2.0
		_ground.shadow_item_cull_mask = Look.LIT_GROUND
		add_child(_ground)
		range_item_cull_mask = Look.LIT_STANDING
	if _ground == null:
		return
	_shadow = move_toward(_shadow, 1.0 if _wants_shadow else 0.0, delta / SHADOW_FADE)
	if _shadow <= 0.0 and not _wants_shadow:
		_ground.queue_free()
		_ground = null
		range_item_cull_mask = Look.LIT_STANDING | Look.LIT_GROUND
		return
	_ground.energy = energy * lerpf(1.0, GROUND_BOOST, _shadow)
	_ground.shadow_color = Color(0, 0, 0, SHADOW_DARKNESS * _shadow)
	# The flames dance a little, and so do the shadows. The light slides down
	# to the ground as the shadows appear.
	_ground.position = _foot * _shadow + Vector2(sin(_t * 7.0) * 0.6, sin(_t * 9.1) * 0.5) * flicker / 0.3


func _enter_tree() -> void:
	_counted = true
	_shining += 1


func _exit_tree() -> void:
	if _counted:
		_shining -= 1
		_counted = false
	_fires.erase(self)


func _process(delta: float) -> void:
	_t += delta
	var e := _full_energy
	if flicker > 0.0:
		e *= 1.0 + flicker * (sin(_t * 11.0) * 0.5 + sin(_t * 17.3) * 0.35 + sin(_t * 29.0) * 0.15)
	if life >= 0.0:
		life -= delta
		if life <= 0.0:
			queue_free()
			return
		var k := life / _full_life
		e *= k * k
	energy = e
	if is_fire:
		if _picked_on != Engine.get_process_frames():
			_picked_on = Engine.get_process_frames()
			var port := get_viewport()
			pick_shadows(port.canvas_transform.affine_inverse() * port.get_visible_rect())
		_update_shadow(delta)
