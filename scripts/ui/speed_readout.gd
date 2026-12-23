class_name SpeedReadout
extends Control
## Shows how fast the game runs on this device. Off until you switch it on:
## F3 on a keyboard, View / Select on a controller, the FPS button on a phone.
## Pressing again hides it. On phones there's a step in between that draws
## every pixel of the screen, to compare with the normal, lighter picture
## (see tools/web_shell/pixels.js).

enum Mode { OFF, ON, ALL_PIXELS }

## How often the numbers change, in seconds.
const REFRESH := 0.5

var mode := Mode.OFF
var lines := PackedStringArray()
## Real milliseconds of each frame since the numbers last changed.
var _frames := PackedFloat32Array()
var _last_usec := 0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("speed_readout"):
		next_mode()
	if mode == Mode.OFF:
		return
	# The real clock, because hit-stop slows the game's own.
	var now := Time.get_ticks_usec()
	add_frame((now - _last_usec) / 1000.0)
	_last_usec = now


## Off -> on -> (phones: every pixel) -> off.
func next_mode() -> void:
	match mode:
		Mode.OFF:
			mode = Mode.ON
		Mode.ON:
			mode = Mode.ALL_PIXELS if _can_switch_pixels() else Mode.OFF
		_:
			mode = Mode.OFF
	if OS.has_feature("web"):
		JavaScriptBridge.eval("if (window.gamePixels) gamePixels.full = %s;" % str(mode == Mode.ALL_PIXELS))
	visible = mode != Mode.OFF
	_frames.clear()
	_last_usec = Time.get_ticks_usec()
	lines = PackedStringArray(["Measuring..."])
	queue_redraw()


func add_frame(ms: float) -> void:
	_frames.append(ms)
	var total := 0.0
	var worst := 0.0
	for f in _frames:
		total += f
		worst = maxf(worst, f)
	if total < REFRESH * 1000.0:
		return
	var average := total / _frames.size()
	_frames.clear()
	var screen := get_window().size if is_inside_tree() else Vector2i.ZERO
	lines = PackedStringArray([
		"%d frames per second" % roundi(1000.0 / average),
		"Frame %.1f ms, slowest %.1f ms" % [average, worst],
		"Picture %d x %d%s" % [screen.x, screen.y, _pixel_note()],
		"Effects %s, %d draws" % [str(Quality.Level.keys()[Quality.level]).to_lower(),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))],
	])
	queue_redraw()


func _pixel_note() -> String:
	if mode == Mode.ALL_PIXELS:
		return " (every pixel)"
	return " (lighter)" if _can_switch_pixels() else ""


func _can_switch_pixels() -> bool:
	return OS.has_feature("web") \
		and bool(JavaScriptBridge.eval("Boolean(window.gamePixels && gamePixels.canSwitch())"))


func _draw() -> void:
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(6, 48, 172, 8 + lines.size() * 12), Color(0.13, 0.09, 0.18, 0.75))
	for i in lines.size():
		draw_string(font, Vector2(12, 61 + i * 12), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color.WHITE)
