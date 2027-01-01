extends Node
## Plays the short sound effects (all made by tools/audio/build_sfx.py).
## Available everywhere as the "Sound" autoload:
##   Sound.play("whoosh")
##   Sound.hit(element, damage)  - the impact sound for an element
## A small pool of players lets several sounds overlap; each play gets a
## slightly different pitch so repeated hits don't sound like a machine.

const SOUNDS := {
	"whoosh": preload("res://sfx/whoosh.wav"),
	"hit_earth": preload("res://sfx/hit_earth.wav"),
	"hit_water": preload("res://sfx/hit_water.wav"),
	"hit_fire": preload("res://sfx/hit_fire.wav"),
	"hit_air": preload("res://sfx/hit_air.wav"),
	"boom": preload("res://sfx/boom.wav"),
	"fizzle": preload("res://sfx/fizzle.wav"),
	"steam": preload("res://sfx/steam.wav"),
	"ignite": preload("res://sfx/ignite.wav"),
	"splash": preload("res://sfx/splash.wav"),
	"knock": preload("res://sfx/knock.wav"),
	"break": preload("res://sfx/break.wav"),
	"rustle": preload("res://sfx/rustle.wav"),
	"blob_pop": preload("res://sfx/blob_pop.wav"),
	"blob_land": preload("res://sfx/blob_land.wav"),
	"blob_catch": preload("res://sfx/blob_catch.wav"),
	"step_grass": preload("res://sfx/step_grass.wav"),
	"step_stone": preload("res://sfx/step_stone.wav"),
	"step_wet": preload("res://sfx/step_wet.wav"),
	"wind_loop": preload("res://sfx/wind_loop.wav"),
	"water_loop": preload("res://sfx/water_loop.wav"),
	"fire_loop": preload("res://sfx/fire_loop.wav"),
}
## Sounds in the world fade with distance, up to this many pixels away.
const HEARING := 260.0
const POOL_SIZE := 10
## Hits at or above this damage also get the deep boom underneath.
const BIG_HIT := 6.0

var _players: Array[AudioStreamPlayer] = []
var _next := 0
## The same for sounds that come from a spot in the world.
var _placed: Array[AudioStreamPlayer2D] = []
var _next_placed := 0
## Name of the last sound asked for (for tests).
var last_played := ""


func _ready() -> void:
	# Keep playing at normal pitch during a hit-stop.
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	for i in POOL_SIZE:
		var p := AudioStreamPlayer2D.new()
		p.max_distance = HEARING
		p.attenuation = 1.6
		add_child(p)
		_placed.append(p)


## `pitch` above 1 plays it higher.
func play(sound: String, volume_db := 0.0, pitch_spread := 0.08, pitch := 1.0) -> void:
	if not SOUNDS.has(sound):
		return
	last_played = sound
	if _players.is_empty():
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = SOUNDS[sound]
	p.volume_db = volume_db
	p.pitch_scale = pitch + randf_range(-pitch_spread, pitch_spread)
	p.play()


## A sound from a spot in the world: quieter further away, and from the left
## or right.
func play_at(sound: String, at: Vector2, volume_db := 0.0, pitch_spread := 0.12) -> void:
	if not SOUNDS.has(sound):
		return
	last_played = sound
	if _placed.is_empty():
		return
	var p := _placed[_next_placed]
	_next_placed = (_next_placed + 1) % _placed.size()
	p.stream = SOUNDS[sound]
	p.global_position = at
	p.volume_db = volume_db
	p.pitch_scale = 1.0 + randf_range(-pitch_spread, pitch_spread)
	p.play()


## Starts an endless sound that belongs to `owner_node`.
func loop(owner_node: Node, sound: String, volume_db := 0.0) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = SOUNDS[sound]
	p.volume_db = volume_db
	owner_node.add_child(p)
	p.play()
	return p


## The same, coming from where `owner_node` is, heard up to `reach` pixels away.
func loop_at(owner_node: Node2D, sound: String, volume_db := 0.0, reach := HEARING) -> AudioStreamPlayer2D:
	var p := AudioStreamPlayer2D.new()
	p.stream = SOUNDS[sound]
	p.volume_db = volume_db
	p.max_distance = reach
	p.attenuation = 1.5
	owner_node.add_child(p)
	p.play()
	return p


## The impact of an attack of `element` that did `damage`.
func hit(element: String, damage: float) -> void:
	var name := "hit_" + element
	if not SOUNDS.has(name):
		name = "hit_earth"
	play(name, linear_to_db(clampf(0.55 + damage * 0.08, 0.55, 1.0)))
	if damage >= BIG_HIT:
		play("boom", -4.0)
