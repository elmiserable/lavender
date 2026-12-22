class_name Prop
extends Node2D
## One object in the world (tree, rock, house...). Built from an entry in
## PropLibrary. Put props under a node with y_sort_enabled so things lower on
## the screen draw in front, which is what gives the 3/4 view its depth.

const SWAY_SHADER := preload("res://shaders/sway.gdshader")
const SHADOW_TEX := preload("res://art/shadow.png")

var kind := ""
var sprite: Sprite2D
var _fade_rect := Rect2()
var _player: Node2D
var _alpha := 1.0


## Makes a ready-to-add prop of the given kind (see PropLibrary).
static func create(prop_kind: String) -> Prop:
	var p := Prop.new()
	p.kind = prop_kind
	p.name = prop_kind
	p._build(PropLibrary.get_def(prop_kind))
	return p


func _build(def: Dictionary) -> void:
	var tex: Texture2D = load("res://art/%s.png" % def["tex"])
	var size := tex.get_size()
	var anchor: Vector2 = def.get("anchor", Vector2(size.x / 2.0, size.y - 1))

	if def.has("shadow"):
		var sh := Sprite2D.new()
		sh.name = "Shadow"
		sh.texture = SHADOW_TEX
		sh.scale = Vector2(def["shadow"][0] / 16.0, def["shadow"][1] / 6.0)
		sh.position = Vector2(def.get("shadow_x", 1), 0)
		sh.z_index = -1  # under every standing thing, above the ground
		add_child(sh)

	sprite = Sprite2D.new()
	sprite.name = "Sprite"
	sprite.texture = tex
	sprite.centered = false
	sprite.offset = -anchor
	if def.get("sway", 0.0) > 0.0:
		var m := ShaderMaterial.new()
		m.shader = SWAY_SHADER
		m.set_shader_parameter("amount", def["sway"])
		sprite.material = m
	add_child(sprite)
	if def.get("flat", false):
		z_index = -2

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

	if def.has("fade"):
		var f: Array = def["fade"]
		_fade_rect = Rect2(f[0], f[1], f[2], f[3])


func _ready() -> void:
	set_process(_fade_rect.size != Vector2.ZERO)


func _process(delta: float) -> void:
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
