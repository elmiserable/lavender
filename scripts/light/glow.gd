class_name Glow
extends PointLight2D
## A light from a fire, a spell or an impact. Lights up the ground and the
## side of things that faces it. There's a limit to how many shine at once
## (Quality.max_lights); extra ones are simply skipped.

const FALLOFF := preload("res://art/light.png")

static var _shining := 0

## Seconds left; below zero it shines until it's removed.
var life := -1.0
var _full_life := 1.0
var _full_energy := 1.0
## How much it flickers (0 = steady).
var flicker := 0.0
var _t := randf() * 10.0
var _counted := false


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


func _enter_tree() -> void:
	_counted = true
	_shining += 1


func _exit_tree() -> void:
	if _counted:
		_shining -= 1
		_counted = false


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
