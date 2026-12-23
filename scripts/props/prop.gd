class_name Prop
extends Node2D
## One object in the world (tree, rock, house...). Built from an entry in
## PropLibrary. Put props under a node with y_sort_enabled so things lower on
## the screen draw in front, which is what gives the 3/4 view its depth.

var kind := ""
var sprite: Sprite2D
var _fade_rect := Rect2()
var _player: Node2D
var _alpha := 1.0
## How far the top is bent by a hit, a gust or a bump, and how fast it moves.
var _bend := 0.0
var _bend_speed := 0.0


## Makes a ready-to-add prop of the given kind (see PropLibrary).
static func create(prop_kind: String) -> Prop:
	var p := Prop.new()
	p.kind = prop_kind
	p.name = prop_kind
	p._build(PropLibrary.get_def(prop_kind))
	return p


func _build(def: Dictionary) -> void:
	var tex := Look.texture(def["tex"])
	var size := tex.get_size()
	var anchor: Vector2 = def.get("anchor", Vector2(size.x / 2.0, size.y - 1))

	sprite = Sprite2D.new()
	sprite.name = "Sprite"
	sprite.texture = tex
	sprite.centered = false
	sprite.offset = -anchor
	if def.has("frames"):
		sprite.hframes = def["frames"]
		anchor.x = size.x / def["frames"] / 2.0
		sprite.offset = -anchor
	var plant: bool = def.get("plant", false)
	var sway: float = def.get("sway", 0.0)
	if plant:
		sprite.material = Look.foliage()
		sprite.self_modulate = Color(sway, 1.0, 1.0)
	else:
		sprite.material = Look.swaying(sway) if sway > 0.0 else Look.standing()
	add_child(sprite)
	if def.get("flat", false):
		z_index = -2
	if def.has("shadow"):
		Look.contact_shadow(self, Vector2(def["shadow"][0], def["shadow"][1]),
			Vector2(def.get("shadow_x", 1), 0))
		var cast := Look.cast_shadow(self, sprite, true)
		if sway > 0.0 and not plant:
			cast.sway = sway
		Look.reflect(self, sprite, true)
	if sway > 0.0 and not plant:
		add_to_group("rustlers")

	var box := Rect2()
	if def.has("solid"):
		var s: Array = def["solid"]
		box = Rect2(-s[0] / 2.0, -s[1], s[0], s[1])
	elif def.has("solid_rect"):
		var r: Array = def["solid_rect"]
		box = Rect2(r[0], r[1], r[2], r[3])
	if box.size != Vector2.ZERO:
		var body := StaticBody2D.new()
		body.name = "Body"
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = box.size
		shape.shape = rect
		shape.position = box.get_center()
		body.add_child(shape)
		add_child(body)
		Look.block_light(self, box.size, box.get_center())

	if def.has("fade"):
		var f: Array = def["fade"]
		_fade_rect = Rect2(f[0], f[1], f[2], f[3])


func _ready() -> void:
	set_process(_fade_rect.size != Vector2.ZERO)


## Shakes a tree or bush away from a blow: it bends, swings back, and loses
## some leaves.
func rustle(dir: Vector2, power := 1.0) -> void:
	_bend_speed += signf(dir.x + 0.01) * 60.0 * power
	set_process(true)
	if is_inside_tree():
		var tall := sprite.texture.get_height() * 0.6
		Debris.burst(get_tree(), Debris.LEAVES, global_position, int(3 + 4 * power), tall, dir * 12.0)
		Sound.play_at("rustle", global_position, -6.0)


func _swing(delta: float) -> void:
	if absf(_bend) < 0.02 and absf(_bend_speed) < 0.5:
		return
	_bend_speed += -_bend * 220.0 * delta
	_bend_speed *= exp(-4.0 * delta)
	_bend = clampf(_bend + _bend_speed * delta, -6.0, 6.0)
	if absf(_bend) < 0.02 and absf(_bend_speed) < 0.5:
		_bend = 0.0
		Look.share_again(sprite)
		return
	Look.set_own(sprite, "shove", _bend)


func _process(delta: float) -> void:
	_swing(delta)
	if _fade_rect.size == Vector2.ZERO:
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")
		if _player == null:
			return
	# See-through when the player walks behind (above our feet, inside the area).
	var rel := _player.global_position - global_position
	# Check the player's middle, not their feet, so it fades as soon as
	# the body disappears behind the leaves.
	var behind := rel.y < 0.0 and _fade_rect.has_point(rel + Vector2(0, -16))
	_alpha = move_toward(_alpha, 0.45 if behind else 1.0, delta * 4.0)
	sprite.modulate.a = _alpha
