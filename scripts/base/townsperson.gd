class_name Townsperson
extends Node2D
## Someone you freed: they stand where they are, breathe, blink, and turn to
## look at you when you come close. PLACEHOLDERS: who they are and what they
## look like. The pictures (art/people.png) come from tools/art/people.py.

const LOOKS := 3
## The sheet holds the hero's "idle" and "blink" frames, five directions each.
const IDLE_FRAMES := 6
const FRAME_TIME := 0.45
const NOTICE := 80.0

var look := 0
var sprite: Sprite2D
var _t := randf() * 10.0
var _blink_in := 2.0
var _sector := 0


static func create(which: int) -> Townsperson:
	var p := Townsperson.new()
	p.name = "Townsperson"
	p.look = which
	return p


func _init() -> void:
	Look.contact_shadow(self, Vector2(14, 6))
	sprite = Sprite2D.new()
	sprite.texture = Look.texture("people")
	sprite.material = Look.standing()
	sprite.hframes = IDLE_FRAMES * 2
	sprite.vframes = PlayerFrames.ROWS * LOOKS
	sprite.offset = Vector2(0, PlayerFrames.SIZE.y / 2.0 - PlayerFrames.GROUND)
	add_child(sprite)
	Look.cast_shadow(self, sprite)
	Look.reflect(self, sprite)


func _ready() -> void:
	add_to_group("townspeople")
	_show()


func _process(delta: float) -> void:
	_t += delta
	_blink_in -= delta
	if _blink_in < -PlayerVisual.BLINK_TIME:
		_blink_in = randf_range(1.8, 5.0)
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var angle := 0.0
	if player and player.global_position.distance_to(global_position) < NOTICE:
		angle = PlayerVisual.angle_of(player.global_position - global_position)
	_sector = PlayerVisual.sector_of(angle, _sector)
	_show()


func _show() -> void:
	var col := int(_t / FRAME_TIME) % IDLE_FRAMES + (IDLE_FRAMES if _blink_in <= 0.0 else 0)
	sprite.frame_coords = Vector2i(col, look * PlayerFrames.ROWS + absi(_sector))
	sprite.flip_h = _sector < 0
