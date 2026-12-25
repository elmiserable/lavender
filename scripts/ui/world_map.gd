class_name WorldMap
extends Control
## The world map, opened at the map table. Pick a place, read what it offers,
## go. The game stands still meanwhile.
##   Keyboard: A / D or arrows, E / Enter / Space to go, Esc to close.
##   Mouse: click a place, click the button.
##   Controller: stick or D-pad, A to go, B to close.
##   Touch: tap a place, tap the button.

signal travel_asked(region: String)

const PICTURE := preload("res://art/world_map.png")
const PAPER := Color(0.13, 0.09, 0.18, 0.96)
const CREAM := Color(0.92, 0.86, 0.75)
const GOLD := Color(1.0, 0.89, 0.63)
const START_OVER := "start_over"
## A comfortable size for a thumb.
const PIN_REACH := 26.0

## What the cursor steps through: the places you can travel to, then "start over".
var entries: Array = Regions.ORDER.filter(func(id: String) -> bool: return id != Regions.BASE) + [START_OVER]
var selected := 0
## Closed, but waiting for the buttons to be let go, so that the press that
## closed it doesn't also attack or dash.
var _closing := false
## Ignores the press that opened it.
var _armed := false
var _sure := false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


func open() -> void:
	if visible:
		return
	visible = true
	_armed = false
	_closing = false
	_sure = false
	# Start on the place you need next.
	var b := Progress.next_building()
	selected = entries.find(Buildings.DATA[b]["mission"]) if b != "" else 0
	Engine.time_scale = 1.0
	get_tree().paused = true
	_show_touch_controls(false)
	Sound.play("rustle", -4.0)
	queue_redraw()


func close() -> void:
	visible = false
	_closing = true


func _show_touch_controls(on: bool) -> void:
	var touch := get_parent().get_node_or_null("TouchControls")
	if touch:
		touch.release_all()
		touch.visible = on and touch.should_show()


func _any_button_held() -> bool:
	return ["menu_ok", "menu_back", "interact", "attack", "dash"].any(Input.is_action_pressed)


func _process(_delta: float) -> void:
	if _closing:
		if not _any_button_held():
			_closing = false
			get_tree().paused = false
			_show_touch_controls(true)
		return
	if not visible:
		return
	queue_redraw()
	if not _armed:
		_armed = not _any_button_held()
		return
	if Input.is_action_just_pressed("menu_prev"):
		select(posmod(selected - 1, entries.size()))
	elif Input.is_action_just_pressed("menu_next"):
		select(posmod(selected + 1, entries.size()))
	elif Input.is_action_just_pressed("menu_ok"):
		confirm()
	elif Input.is_action_just_pressed("menu_back"):
		close()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	var tapped: bool = event is InputEventScreenTouch and event.pressed
	var clicked: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if tapped or clicked:
		press_at(event.position)


## A click or tap at `pos`.
func press_at(pos: Vector2) -> void:
	if close_rect().grow(6.0).has_point(pos):
		close()
	elif go_rect().grow(4.0).has_point(pos):
		confirm()
	elif start_over_rect().grow(4.0).has_point(pos):
		select(entries.size() - 1)
	else:
		for i in entries.size() - 1:
			if pin_at(entries[i]).distance_to(pos) < PIN_REACH:
				select(i)


func select(i: int) -> void:
	if i != selected:
		Sound.play("step_stone", -10.0)
		_sure = false
	selected = i


## The button: travel there, or start over (asks once more first).
func confirm() -> void:
	var id: String = entries[selected]
	if id == START_OVER:
		if not _sure:
			_sure = true
			return
		Progress.start_over()
		close()
		get_tree().paused = false
		get_tree().reload_current_scene()
		return
	if not Progress.is_open(id):
		Sound.play("fizzle")
		return
	visible = false
	travel_asked.emit(id)


func panel_rect() -> Rect2:
	var s := Vector2(606, 300)
	return Rect2(((size - s) / 2.0).floor(), s)


func map_rect() -> Rect2:
	return Rect2(panel_rect().position + Vector2(12, 40), PICTURE.get_size() * 2.0)


func pin_at(id: String) -> Vector2:
	return map_rect().position + Vector2(Regions.get_def(id)["pin"]) * 2.0


func go_rect() -> Rect2:
	return Rect2(panel_rect().position + Vector2(380, 224), Vector2(212, 40))


func close_rect() -> Rect2:
	return Rect2(panel_rect().position + Vector2(562, 6), Vector2(36, 28))


func start_over_rect() -> Rect2:
	return Rect2(panel_rect().position + Vector2(12, 270), Vector2(80, 22))


func _draw() -> void:
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.03, 0.1, 0.55))
	var panel := panel_rect()
	draw_rect(panel, PAPER)
	draw_rect(panel, Color(CREAM, 0.6), false, 2.0)
	draw_string(font, panel.position + Vector2(14, 27), "Where to?", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, GOLD)
	var x := close_rect()
	draw_rect(x, Color(1, 1, 1, 0.12))
	draw_line(x.get_center() + Vector2(-6, -6), x.get_center() + Vector2(6, 6), CREAM, 2.0)
	draw_line(x.get_center() + Vector2(6, -6), x.get_center() + Vector2(-6, 6), CREAM, 2.0)
	draw_texture_rect(PICTURE, map_rect(), false)
	_draw_pin(font, Regions.BASE, false)
	for i in entries.size() - 1:
		_draw_pin(font, entries[i], i == selected)
	var over := start_over_rect()
	var over_on: bool = entries[selected] == START_OVER
	draw_rect(over, Color(1, 1, 1, 0.2 if over_on else 0.07))
	if over_on:
		draw_rect(over, GOLD, false, 1.5)
	draw_string(font, over.position + Vector2(0, 15), "Start over", HORIZONTAL_ALIGNMENT_CENTER, over.size.x, 10, CREAM)
	_draw_hint(font, panel)
	_draw_details(font, panel.position + Vector2(380, 40))


func _draw_hint(font: Font, panel: Rect2) -> void:
	var hint := "A / D choose    E go    Esc close"
	match GameInput.aim_mode:
		GameInput.AimMode.STICK:
			hint = "Stick or D-pad choose    A go    B close"
		GameInput.AimMode.TOUCH:
			hint = "Tap a place"
		GameInput.AimMode.MOUSE:
			hint = "Click a place, or A / D, E, Esc"
	draw_string(font, panel.position + Vector2(104, 285), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(CREAM, 0.7))


func _draw_pin(font: Font, id: String, on: bool) -> void:
	var at := pin_at(id)
	var c := GOLD if id == Regions.BASE else Color(0.79, 0.28, 0.31)
	if not Progress.is_open(id):
		c = Color(0.45, 0.43, 0.52)
	elif Progress.is_mission_done(id):
		c = Color(0.4, 0.66, 0.32)
	var r := 9.0 + (1.5 * sin(Time.get_ticks_msec() * 0.006) + 2.0 if on else 0.0)
	if on:
		draw_arc(at, r + 5.0, 0, TAU, 32, Color.WHITE, 2.0)
	draw_circle(at, r + 2.0, Color(0.13, 0.09, 0.18))
	draw_circle(at, r, c)
	if not Progress.is_open(id):  # a padlock
		draw_rect(Rect2(at + Vector2(-4, -1), Vector2(8, 6)), CREAM)
		draw_arc(at + Vector2(0, -1), 3.0, PI, TAU, 12, CREAM, 1.5)
	elif Progress.is_mission_done(id):  # a tick
		draw_polyline(PackedVector2Array([at + Vector2(-4, 0), at + Vector2(-1, 3), at + Vector2(4, -4)]), Color.WHITE, 2.0)
	var label: String = Regions.get_def(id)["name"]
	var w := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	draw_rect(Rect2(at + Vector2(-w / 2.0 - 4, 15), Vector2(w + 8, 14)), Color(0.13, 0.09, 0.18, 0.8))
	draw_string(font, at + Vector2(-w / 2.0, 26), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)


func _draw_details(font: Font, at: Vector2) -> void:
	var id: String = entries[selected]
	var lines := details(id)
	draw_string(font, at + Vector2(0, 16), lines[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)
	var y := 38.0
	for i in range(1, lines.size()):
		draw_multiline_string(font, at + Vector2(0, y), lines[i], HORIZONTAL_ALIGNMENT_LEFT, 212, 12, -1,
			CREAM if i == 1 else GOLD)
		y += font.get_multiline_string_size(lines[i], HORIZONTAL_ALIGNMENT_LEFT, 212, 12).y + 10.0
	var can: bool = id == START_OVER or Progress.is_open(id)
	var go := go_rect()
	draw_rect(go, GOLD if can else Color(0.35, 0.33, 0.42))
	var text := "Go"
	if id == START_OVER:
		text = "Yes, start over" if _sure else "Start over"
	elif not can:
		text = "Closed"
	draw_string(font, go.position + Vector2(0, 26), text, HORIZONTAL_ALIGNMENT_CENTER, go.size.x, 16,
		Color(0.13, 0.09, 0.18) if can else CREAM)


## What the side panel says about an entry: title, then a paragraph each.
static func details(id: String) -> PackedStringArray:
	if id == START_OVER:
		return PackedStringArray(["Start over",
			"Your resources, missions and buildings are gone for good. This can't be undone."])
	var def := Regions.get_def(id)
	var out := PackedStringArray([def["name"], def["about"]])
	if not Progress.is_open(id):
		out.append("Opens when you build the %s." % str(Buildings.DATA[def["needs"]]["name"]).to_lower())
	if def.get("resource", "") != "":
		out.append("Mostly gives: %s" % def["resource"])
	var m := Regions.mission_of(id)
	if not m.is_empty():
		if Progress.is_mission_done(id):
			out.append("Mission done")
		else:
			out.append("Mission: %s, %d / %d" % [m["text"], Progress.mission_count(id), m["count"]])
	return out
