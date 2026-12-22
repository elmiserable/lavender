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
}
const POOL_SIZE := 10
## Hits at or above this damage also get the deep boom underneath.
const BIG_HIT := 6.0

var _players: Array[AudioStreamPlayer] = []
var _next := 0
## Name of the last sound asked for (for tests).
var last_played := ""


func _ready() -> void:
	# Keep playing at normal pitch during a hit-stop.
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)


func play(sound: String, volume_db := 0.0, pitch_spread := 0.08) -> void:
	if not SOUNDS.has(sound):
		return
	last_played = sound
	if _players.is_empty():
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = SOUNDS[sound]
	p.volume_db = volume_db
	p.pitch_scale = 1.0 + randf_range(-pitch_spread, pitch_spread)
	p.play()


## The impact of an attack of `element` that did `damage`.
func hit(element: String, damage: float) -> void:
	var name := "hit_" + element
	if not SOUNDS.has(name):
		name = "hit_earth"
	play(name, linear_to_db(clampf(0.55 + damage * 0.08, 0.55, 1.0)))
	if damage >= BIG_HIT:
		play("boom", -4.0)
