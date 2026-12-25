class_name LooseBody
extends RigidBody2D
## A thing that isn't fixed to the ground: crates, barrels, rocks and
## boulders. You can push it by walking into it, attacks shove it, it bumps
## into other things and comes to rest. Wooden ones break and burn. Piles of
## something you gather break only with their own element.
##
## To add one: a picture in art/ and a line in KINDS.

signal broken

## weight: heavier = harder to move. toughness: damage it takes to break
## (0 = never). needs: the only element that breaks it (none = any attack).
## gives: resources that pop out when it breaks. boxy: flat sides instead of round ones. size: footprint. feet: the pixel that stands on the ground.
const KINDS := {
	"crate": {"weight": 2.0, "toughness": 5.0, "size": Vector2(14, 7), "feet": Vector2(8, 15),
		"shadow": Vector2(16, 5), "bits": Debris.WOOD, "burns": true, "boxy": true},
	"barrel": {"weight": 1.5, "toughness": 5.0, "size": Vector2(11, 6), "feet": Vector2(7, 17),
		"shadow": Vector2(14, 5), "bits": Debris.WOOD, "burns": true},
	"logs": {"weight": 5.0, "toughness": 2.0, "needs": Elements.AIR, "size": Vector2(20, 8), "feet": Vector2(12, 16),
		"shadow": Vector2(24, 6), "bits": Debris.WOOD, "burns": true, "boxy": true, "gives": {"wood": 3}},
	"stones": {"weight": 7.0, "toughness": 4.0, "needs": Elements.EARTH, "size": Vector2(20, 8), "feet": Vector2(12, 16),
		"shadow": Vector2(24, 6), "bits": Debris.STONE, "gives": {"stone": 3}},
	"clay_lumps": {"weight": 6.0, "toughness": 6.0, "needs": Elements.WATER, "size": Vector2(20, 8),
		"feet": Vector2(12, 16), "shadow": Vector2(24, 6), "bits": Debris.EARTH, "gives": {"clay": 3}},
	"ore_lumps": {"weight": 7.0, "toughness": 8.0, "needs": Elements.FIRE, "size": Vector2(20, 8),
		"feet": Vector2(12, 16), "shadow": Vector2(24, 6), "bits": Debris.STONE, "gives": {"metal": 3}},
	"rock_small": {"weight": 1.2, "toughness": 0.0, "size": Vector2(9, 5), "feet": Vector2(6, 9),
		"shadow": Vector2(12, 4), "bits": Debris.STONE},
	"rock": {"weight": 8.0, "toughness": 0.0, "size": Vector2(17, 8), "feet": Vector2(11, 15),
		"shadow": Vector2(22, 6), "bits": Debris.STONE},
}
## How quickly the ground slows a sliding thing. A shove of speed v carries
## it about v / DAMP pixels.
const DAMP := 5.0
const GRAVITY := 320.0
const BURN_TIME := 3.5

var kind := "crate"
var sprite: Sprite2D
var hit_radius := 9.0
## The element symbol over it (null if any attack works).
var need_sign: NeedSign
var health := 0.0
var burn_left := 0.0
var wet_left := 0.0
## How high it is right now (heavy shoves make it hop).
var height := 0.0
var _up := 0.0
var _tilt := 0.0
var _tilt_speed := 0.0
var _thud_wait := 0.0
var _shadow: SunShadow
var _flame: Sprite2D
var _glow: Glow


static func create(which: String) -> LooseBody:
	var b := LooseBody.new()
	b.build(which)
	return b


func build(which: String) -> void:
	kind = which
	name = which.capitalize().replace(" ", "")
	var def: Dictionary = KINDS[which]
	mass = def["weight"]
	health = def["toughness"]
	gravity_scale = 0.0
	lock_rotation = true
	linear_damp = DAMP
	collision_layer = Layers.SOLID
	collision_mask = Layers.SOLID | Layers.WATER_EDGE
	contact_monitor = true
	max_contacts_reported = 2
	var stuff := PhysicsMaterial.new()
	stuff.friction = 0.3
	stuff.bounce = 0.25
	physics_material_override = stuff
	Look.contact_shadow(self, def["shadow"], Vector2(1, 0))
	sprite = Sprite2D.new()
	sprite.texture = Look.texture(which)
	sprite.centered = false
	sprite.offset = -def["feet"]
	sprite.material = Look.standing()
	add_child(sprite)
	_shadow = Look.cast_shadow(self, sprite)
	Look.reflect(self, sprite)
	Look.block_light(self, def["size"], Vector2(0, -def["size"].y / 2.0))
	var shape := CollisionShape2D.new()
	if def.get("boxy", false):
		var box := RectangleShape2D.new()  # flat sides, so it can be pushed straight
		box.size = def["size"]
		shape.shape = box
	else:
		var capsule := CapsuleShape2D.new()  # rounded, so you slip past
		capsule.radius = def["size"].y / 2.0
		capsule.height = def["size"].x
		shape.shape = capsule
		shape.rotation = PI / 2.0
	shape.position = Vector2(0, -def["size"].y / 2.0)
	add_child(shape)
	if needs() != "":
		need_sign = NeedSign.create(needs(), 22.0)
		add_child(need_sign)


func _ready() -> void:
	add_to_group("loose")
	if needs() != "":
		add_to_group("gather")
	add_to_group("grass_pushers")
	body_entered.connect(_on_bump)


## The only element that breaks it ("" = any attack does).
func needs() -> String:
	return KINDS[kind].get("needs", "")


func hit_center() -> Vector2:
	return global_position + Vector2(0, -7)


## Shoves it. `speed` is how fast a middling (weight 2) thing would go; a hard
## enough shove also makes it hop.
func shove(speed: Vector2, hop := 0.0) -> void:
	sleeping = false
	apply_central_impulse(speed * 2.0)
	_tilt_speed += clampf(speed.x / mass * 0.06, -6.0, 6.0)
	if hop > 0.0 and height <= 0.0:
		_up = hop / sqrt(mass)


## Takes damage from an attack of `element`. Returns true if that broke it.
func hurt(damage: float, dir := Vector2.ZERO, element := "") -> bool:
	if KINDS[kind]["toughness"] <= 0.0 or health <= 0.0:
		return false
	if needs() != "" and element != needs():
		need_sign.shake()
		Sound.play_at("knock", global_position, -12.0)
		return false
	health -= damage
	Debris.burst(get_tree(), KINDS[kind]["bits"], global_position, 3, 8.0, dir * 40.0)
	if health > 0.0:
		Sound.play_at("knock", global_position, -4.0)
		return false
	break_apart(dir)
	return true


## `burnt` = it went up in flames, so there is nothing left to pick up.
func break_apart(dir := Vector2.ZERO, burnt := false) -> void:
	health = 0.0
	Debris.burst(get_tree(), KINDS[kind]["bits"], global_position, 16, 7.0, dir * 70.0, 1.2)
	Sound.play_at("break", global_position)
	var gives: Dictionary = {} if burnt else KINDS[kind].get("gives", {})
	for resource in gives:
		ResourceDrop.scatter(get_parent(), position, resource, gives[resource])
	broken.emit()
	queue_free()


## Sets it on fire, if it's wood and dry.
func ignite() -> void:
	if burn_left > 0.0 or wet_left > 0.0 or not KINDS[kind].get("burns", false):
		return
	burn_left = BURN_TIME
	_flame = Sprite2D.new()
	_flame.texture = preload("res://art/flame.png")
	_flame.hframes = 4
	_flame.offset = Vector2(0, -14)
	_flame.scale = Vector2(1.3, 1.2)
	_flame.material = Look.plain()
	add_child(_flame)
	_glow = Glow.burn(self, 56.0, 0.8, 0.3, Vector2(0, -KINDS[kind]["size"].y / 2.0))
	add_to_group("fire_sources")


## Puts it out, and keeps it from burning for a while.
func soak() -> void:
	if burn_left > 0.0:
		_stop_burning()
		Debris.burst(get_tree(), Debris.STEAM, global_position, 6, 8.0)
		Sound.play_at("steam", global_position, -4.0)
	wet_left = 8.0


func _stop_burning() -> void:
	burn_left = 0.0
	remove_from_group("fire_sources")
	if _flame:
		_flame.queue_free()
		_flame = null
	if _glow:
		_glow.queue_free()
		_glow = null


func _on_bump(other: Node) -> void:
	var speed := linear_velocity.length()
	if _thud_wait > 0.0 or speed < 18.0:
		return
	_thud_wait = 0.15
	Sound.play_at("knock" if kind != "rock" else "hit_earth", global_position,
		linear_to_db(clampf(speed / 130.0, 0.1, 0.8)))
	if other is LooseBody and burn_left > 0.0:
		other.ignite()


func _physics_process(delta: float) -> void:
	_thud_wait = maxf(0.0, _thud_wait - delta)
	wet_left = maxf(0.0, wet_left - delta)
	if burn_left > 0.0:
		burn_left -= delta
		_flame.frame = int(burn_left * 11.0) % 4
		var char_ := 1.0 - 0.6 * (1.0 - burn_left / BURN_TIME)
		sprite.modulate = Color(char_, char_ * 0.92, char_ * 0.92)
		var field := ElementField.of(get_tree())
		if field and randf() < delta * 2.0:
			field.ignite(global_position + Vector2.from_angle(randf() * TAU) * 9.0, 2)
		if burn_left <= 0.0:
			_stop_burning()
			Debris.burst(get_tree(), Debris.SMOKE, global_position, 5, 8.0)
			break_apart(Vector2.ZERO, true)
			return
	if height > 0.0 or _up > 0.0:
		_up -= GRAVITY * delta
		height = maxf(0.0, height + _up * delta)
		if height <= 0.0:
			_up = 0.0
			if mass > 3.0 or linear_velocity.length() > 30.0:
				Debris.burst(get_tree(), Debris.EARTH, global_position, 3, 1.0)
			Sound.play_at("knock", global_position, -10.0)
		sprite.position.y = -height
		_shadow.lift = height
	# Rocks about on its base when shoved, then settles.
	if absf(_tilt) > 0.002 or absf(_tilt_speed) > 0.02:
		_tilt_speed += -_tilt * 160.0 * delta
		_tilt_speed *= exp(-7.0 * delta)
		_tilt = clampf(_tilt + _tilt_speed * delta, -0.35, 0.35)
		sprite.rotation = _tilt
