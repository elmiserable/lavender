class_name Look
extends RefCounted
## How things are lit, in one place: the shared materials, pictures with
## normal maps, and helpers that give a thing its shadow and its reflection.
##
## Every sprite of a kind shares one material, so the graphics card can draw
## them together.

## Who sees what. The normal picture shows layer 1; the shade map (see
## SunLight) only looks at layer 2.
const LAYER_SEEN := 1
const LAYER_SHADE := 2
## Light groups: standing things, and the ground. Firelight throws shadows
## on the ground only; a tree trunk's shadow must not cut through its leaves.
const LIT_STANDING := 1
const LIT_GROUND := 4

const SHADOW_OVAL := preload("res://art/shadow.png")

static var _made := {}
static var _textures := {}


## Things that stand up: people, trees, crates.
static func standing() -> ShaderMaterial:
	return _shader("standing")


## Grass and flowers that part and bend.
static func foliage() -> ShaderMaterial:
	return _shader("foliage")


## The same for things that sway in the wind.
static func swaying(amount: float) -> ShaderMaterial:
	var key := "sway%.2f" % amount
	if not _made.has(key):
		var m := standing().duplicate() as ShaderMaterial
		m.set_shader_parameter("sway", amount)
		_made[key] = m
	return _made[key]


## Sets a value on this one sprite only (it gets its own copy of the shared
## material, so use it for passing things like being wet or shaken).
static func set_own(sprite: Sprite2D, value_name: String, value: Variant) -> void:
	if not sprite.has_meta("shared_material"):
		sprite.set_meta("shared_material", sprite.material)
		sprite.material = sprite.material.duplicate()
	(sprite.material as ShaderMaterial).set_shader_parameter(value_name, value)


## Back to the shared material.
static func share_again(sprite: Sprite2D) -> void:
	if sprite.has_meta("shared_material"):
		sprite.material = sprite.get_meta("shared_material")
		sprite.remove_meta("shared_material")


## Not touched by light or shade: numbers, marks.
static func plain() -> CanvasItemMaterial:
	if not _made.has("plain"):
		var m := CanvasItemMaterial.new()
		m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		_made["plain"] = m
	return _made["plain"]


## Gives off light itself: adds to what's behind it.
static func glowing() -> CanvasItemMaterial:
	if not _made.has("glowing"):
		var m := CanvasItemMaterial.new()
		m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_made["glowing"] = m
	return _made["glowing"]


static func _shader(which: String) -> ShaderMaterial:
	if not _made.has(which):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/%s.gdshader" % which)
		_made[which] = m
	return _made[which]


## A picture from art/ together with its normal map, if it has one, so
## lights can shade it.
static func texture(name: String) -> Texture2D:
	if not _textures.has(name):
		var plain_tex: Texture2D = load("res://art/%s.png" % name)
		var normal_path := "res://art/%s_n.png" % name
		if ResourceLoader.exists(normal_path):
			var t := CanvasTexture.new()
			t.diffuse_texture = plain_tex
			t.normal_texture = load(normal_path)
			_textures[name] = t
		else:
			_textures[name] = plain_tex
	return _textures[name]


## Gives `sprite` a long shadow away from the sun. `parent` stands at the
## feet. Moving things keep it up to date; `still` ones never change picture.
static func cast_shadow(parent: Node2D, sprite: Sprite2D, still := false) -> SunShadow:
	var s := SunShadow.new()
	s.source = sprite
	s.name = "SunShadow"
	s.material = _shader("sun_shadow")
	s.set_process(not still)
	_only_in_shade_map(parent, s)
	s.copy_source()
	return s


## The soft dark spot right under a thing. `size` is in world pixels.
static func contact_shadow(parent: Node2D, size: Vector2, at := Vector2.ZERO) -> Sprite2D:
	var s := Sprite2D.new()
	s.name = "Shadow"
	s.texture = SHADOW_OVAL
	s.scale = size / Vector2(16.0, 6.0)
	s.position = at
	s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	s.material = _shader("contact_shadow")
	_only_in_shade_map(parent, s)
	return s


static func _only_in_shade_map(parent: Node2D, child: CanvasItem) -> void:
	# The shade map only finds a node if its parents are on its layer too.
	parent.visibility_layer |= LAYER_SHADE
	child.visibility_layer = LAYER_SHADE
	child.light_mask = 0
	parent.add_child(child)


## Mirrors `sprite` in the water in front of it. Hidden while there's none.
static func reflect(parent: Node2D, sprite: Sprite2D, still := false) -> WaterReflection:
	var r := WaterReflection.new()
	r.source = sprite
	r.name = "Reflection"
	r.material = _shader("reflection")
	r.z_index = -9
	r.z_as_relative = false
	r.light_mask = 0
	r.still = still
	parent.add_child(r)
	return r


## Blocks firelight, so the thing throws a shadow on the ground in dark
## spots and near fires. `size` is its footprint.
static func block_light(parent: Node2D, size: Vector2, at := Vector2.ZERO) -> void:
	var o := LightOccluder2D.new()
	var p := OccluderPolygon2D.new()
	var h := size / 2.0
	p.polygon = PackedVector2Array([Vector2(-h.x, 0), Vector2(-h.x * 0.6, -h.y), Vector2(h.x * 0.6, -h.y),
		Vector2(h.x, 0), Vector2(h.x * 0.6, h.y), Vector2(-h.x * 0.6, h.y)])
	# Only the sides facing a light block it. So a fire inside the footprint
	# (a burning crate, or someone standing in flames) still lights the ground.
	p.cull_mode = OccluderPolygon2D.CULL_CLOCKWISE
	o.occluder = p
	o.position = at
	o.occluder_light_mask = LIT_GROUND
	parent.add_child(o)
