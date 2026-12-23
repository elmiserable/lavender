extends Node
## How many extras to draw. Starts high on a computer and lower in a phone's
## browser, and steps down by itself when the game can't keep up, so it
## stays smooth everywhere. Available as the "Quality" autoload.

enum Level { LOW, MEDIUM, HIGH }

var level := Level.HIGH:
	set(value):
		level = value
		_apply()
## What the levels switch.
var reflections := true
var fire_shadows := true
## How many fires besides campfires may throw shadows at once (see Glow).
var max_fire_shadows := 3
## How many lights from fires and attacks may shine at once.
var max_lights := 10

const TOO_SLOW := 45.0
## Seconds in a row it has to be too slow before it steps down.
const PATIENCE := 4.0
var _slow_for := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var phone := OS.has_feature("web_android") or OS.has_feature("web_ios") or OS.has_feature("mobile")
	level = Level.MEDIUM if phone else Level.HIGH


func _apply() -> void:
	reflections = level != Level.LOW
	fire_shadows = level == Level.HIGH
	max_fire_shadows = 3 if fire_shadows else 0
	max_lights = [3, 6, 10][level]


func _process(delta: float) -> void:
	# Loading, a hidden tab or a pause isn't a slow phone.
	var real := delta / maxf(Engine.time_scale, 0.01)
	watch(real, Engine.get_frames_per_second())


## Counts how long it has been too slow, and steps down if that lasts.
func watch(delta: float, fps: float) -> void:
	if level == Level.LOW or fps <= 1.0 or fps >= TOO_SLOW or delta > 0.5:
		_slow_for = 0.0
		return
	_slow_for += delta
	if _slow_for >= PATIENCE:
		_slow_for = 0.0
		level = (level - 1) as Level
