class_name Afflictions
extends Node2D
## What sticks to something you hit: it can be wet or on fire, never both.
## Being on fire hurts a little for a few seconds; being wet stops that and
## protects from it. Add one as a child of a target and give it the target's
## sprite; it calls the target's burn_hurt(damage).

const BURN_TIME := 2.4
const BURN_EVERY := 0.6
const BURN_DAMAGE := 1.0
const WET_TIME := 6.0

var sprite: Sprite2D
var burn_left := 0.0
var wet_left := 0.0
var _next_hurt := 0.0
var _drip := 0.0
var _flame: Sprite2D
var _glow: Glow


func _init() -> void:
	name = "Afflictions"


## Call when an attack of `element` lands.
func hit_by(element: String) -> void:
	match element:
		Elements.WATER:
			soak()
		Elements.FIRE:
			ignite()
		Elements.EARTH:
			put_out()  # dirt smothers


func is_burning() -> bool:
	return burn_left > 0.0


func ignite() -> void:
	if wet_left > 0.0:
		# The fire is spent on drying it.
		wet_left = 0.0
		_set_wet(0.0)
		_steam()
		return
	if burn_left <= 0.0:
		_next_hurt = BURN_EVERY
		if _flame == null:
			_flame = Sprite2D.new()
			_flame.texture = preload("res://art/flame.png")
			_flame.hframes = 4
			_flame.offset = Vector2(0, -9)
			_flame.material = Look.plain()
			add_child(_flame)
		_flame.visible = true
		if is_inside_tree():
			_glow = Glow.carry(self, Color(1.0, 0.5, 0.18), 48.0, 0.75, 0.3)
	burn_left = BURN_TIME


func soak() -> void:
	if burn_left > 0.0:
		put_out()
		_steam()
	wet_left = WET_TIME
	_set_wet(1.0)


func put_out() -> void:
	burn_left = 0.0
	if _flame:
		_flame.visible = false
	if _glow:
		_glow.queue_free()
		_glow = null


func _steam() -> void:
	if is_inside_tree():
		Debris.burst(get_tree(), Debris.STEAM, global_position, 7, 10.0)
		Sound.play_at("steam", global_position, -3.0)


func _set_wet(amount: float) -> void:
	if sprite == null:
		return
	if amount > 0.0:
		Look.set_own(sprite, "wet", amount)
	else:
		Look.share_again(sprite)


func _physics_process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	if burn_left > 0.0:
		burn_left -= delta
		_flame.frame = int(burn_left * 11.0) % 4
		_next_hurt -= delta
		if _next_hurt <= 0.0:
			_next_hurt += BURN_EVERY
			get_parent().burn_hurt(BURN_DAMAGE)
		if burn_left <= 0.0:
			put_out()
	if wet_left > 0.0:
		wet_left -= delta
		_drip -= delta
		if _drip <= 0.0 and is_inside_tree():
			_drip = 0.35
			Debris.burst(get_tree(), Debris.WATER, global_position, 1, 10.0, Vector2.ZERO, 0.15)
		_set_wet(clampf(wet_left / 2.0, 0.0, 1.0))
