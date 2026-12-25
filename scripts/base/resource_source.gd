class_name ResourceSource
extends Node2D
## A big source of a resource: a dead tree, a cracked rock face, a clay bank
## or an ore vein. It stands fixed, gives in only to its own element, shows
## every hit, and gives twice as much as a small pile (see LooseBody). It is
## back on the next trip.
##
## To add one: a picture with three looks side by side and a line in KINDS.

signal gathered

## needs: the only element that works. gives: resource and amount.
## toughness: damage it takes (three ordinary hits). size: footprint.
## tall: where its middle is, for aiming. sign: how high its sign floats.
const KINDS := {
	"dead_tree": {"needs": Elements.AIR, "gives": {"wood": 6}, "toughness": 3.0, "size": Vector2(12, 6),
		"tall": 14.0, "sign": 58.0, "bits": Debris.WOOD, "shadow": Vector2(20, 6)},
	"rock_face": {"needs": Elements.EARTH, "gives": {"stone": 6}, "toughness": 6.0, "size": Vector2(36, 14),
		"tall": 12.0, "sign": 38.0, "bits": Debris.STONE, "shadow": Vector2(40, 8)},
	"clay_bank": {"needs": Elements.WATER, "gives": {"clay": 6}, "toughness": 9.0, "size": Vector2(34, 10),
		"tall": 9.0, "sign": 26.0, "bits": Debris.EARTH, "shadow": Vector2(38, 7)},
	"ore_vein": {"needs": Elements.FIRE, "gives": {"metal": 6}, "toughness": 12.0, "size": Vector2(32, 13),
		"tall": 12.0, "sign": 34.0, "bits": Debris.STONE, "shadow": Vector2(36, 8)},
}
const STAGES := 3
const HOT := Color(1.0, 0.6, 0.25)

var kind := "dead_tree"
var hit_radius := 12.0
var sprite: Sprite2D
var need_sign: NeedSign
var _worked := 0.0
var _done := false
var _body: StaticBody2D
var _glow: Glow


static func create(which: String) -> ResourceSource:
	var s := ResourceSource.new()
	s._build(which)
	return s


func _build(which: String) -> void:
	kind = which
	name = which.to_pascal_case()
	var def: Dictionary = KINDS[which]
	var size: Vector2 = def["size"]
	Look.contact_shadow(self, def["shadow"], Vector2(1, 0))
	sprite = Sprite2D.new()
	sprite.texture = Look.texture(which)
	sprite.hframes = STAGES
	sprite.centered = false
	var picture := sprite.texture.get_size()
	sprite.offset = -Vector2(picture.x / STAGES / 2.0, picture.y - 2.0)
	sprite.material = Look.standing()
	add_child(sprite)
	Look.cast_shadow(self, sprite)
	Look.reflect(self, sprite)
	Look.block_light(self, size, Vector2(0, -size.y / 2.0))
	_body = StaticBody2D.new()
	_body.collision_layer = Layers.SOLID
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = size
	shape.shape = box
	shape.position = Vector2(0, -size.y / 2.0)
	_body.add_child(shape)
	add_child(_body)
	need_sign = NeedSign.create(needs(), def["sign"])
	add_child(need_sign)


func _ready() -> void:
	add_to_group("gather")
	add_to_group("sources")


func needs() -> String:
	return KINDS[kind]["needs"]


func hit_center() -> Vector2:
	return global_position + Vector2(0, -KINDS[kind]["tall"])


## How far along it is: 0 = untouched, up to 2 = the next good hit does it.
func stage() -> int:
	return mini(STAGES - 1, int(_worked / KINDS[kind]["toughness"] * STAGES + 0.001))


## Hits it with `element`. Returns true if that made it give way.
func work(element: String, damage: float, dir := Vector2.ZERO) -> bool:
	if _done:
		return false
	if element != needs():
		need_sign.shake()
		Sound.play_at("knock", global_position, -12.0)
		return false
	_worked += damage
	var def: Dictionary = KINDS[kind]
	Debris.burst(get_tree(), def["bits"], hit_center(), 5, 4.0, dir * 30.0)
	if _worked < def["toughness"]:
		sprite.frame = stage()
		_flinch(dir)
		Sound.play_at("steam" if kind == "ore_vein" else "splash" if kind == "clay_bank" else "knock",
			global_position, -5.0)
		return false
	_give_way(dir)
	return true


## Jolts away from the hit; an ore vein also glows hotter.
func _flinch(dir: Vector2) -> void:
	var tw := create_tween()
	if kind == "dead_tree":
		var lean := 0.07 * signf(dir.x + 0.01)
		tw.tween_property(sprite, "rotation", lean, 0.06)
		tw.tween_property(sprite, "rotation", 0.0, 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)
	else:
		tw.tween_property(sprite, "scale", Vector2(1.05, 0.94), 0.05)
		tw.tween_property(sprite, "scale", Vector2.ONE, 0.18)
	if kind == "ore_vein":
		if _glow == null:
			_glow = Glow.carry(self, HOT, 40.0, 0.5)
		elif is_instance_valid(_glow):
			_glow.set_radius(64.0)


func _give_way(dir: Vector2) -> void:
	_done = true
	var def: Dictionary = KINDS[kind]
	for g in ["gather", "sources"]:
		remove_from_group(g)
	_body.queue_free()
	need_sign.hide()
	for resource in def["gives"]:
		ResourceDrop.scatter(get_parent(), position, resource, def["gives"][resource])
	Debris.burst(get_tree(), def["bits"], global_position, 18, 8.0, dir * 50.0, 1.3)
	Sound.play_at("break", global_position)
	if kind == "ore_vein":
		Debris.burst(get_tree(), Debris.EMBERS, global_position, 14, 8.0)
		Glow.flash(get_parent(), position, HOT, 80.0, 1.4, 0.4)
	Haptics.pulse(0.5, 0.15)
	get_tree().call_group("camera", "add_trauma", 0.2)
	gathered.emit()
	var tw := create_tween()
	if kind == "dead_tree":  # it topples over, away from the gust
		tw.tween_property(sprite, "rotation", PI / 2.0 * signf(dir.x + 0.01), 0.45) \
			.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.tween_callback(func() -> void: Sound.play_at("boom", global_position, -8.0))
	else:
		tw.tween_property(sprite, "scale", Vector2(1.15, 0.2), 0.16)
	tw.tween_property(sprite, "modulate:a", 0.0, 0.15)
	tw.tween_callback(queue_free)
