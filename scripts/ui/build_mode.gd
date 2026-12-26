class_name BuildMode
extends Control
## Building mode, only in the base: choose a thing in the bar, move it where
## you want it, place it. The game stands still meanwhile and the camera
## shows more. It decides nothing itself: BaseBuilder says what fits.
##   Keyboard and mouse: B opens and closes, wheel or Q / E choose, mouse or
##     WASD move, left click or Enter places (or picks up what's there),
##     right click or Delete removes, Esc cancels.
##   Controller: Start opens and closes, LB / RB choose, left stick moves,
##     A places or picks up, X removes, B cancels.
##   Touch: BUILD and DONE, tap in the bar to choose, drag to move, tap a
##     thing to pick it up; PLACE, REMOVE and CANCEL. What you carry floats a
##     little above your finger, so you can see it.

const INK := Color(0.13, 0.09, 0.18, 0.9)
const CREAM := Color(0.92, 0.86, 0.75)
const GOLD := Color(1.0, 0.89, 0.63)
const RED := Color(1.0, 0.55, 0.5)
## The entry in the bar that clears forest.
const LAND := "land"
const SLOT := Vector2(46, 44)
const SLOTS_SHOWN := 7
const PLACE_RADIUS := 34.0
const SMALL_RADIUS := 24.0
## Speed of the pointer with keys or a stick, in world pixels per second.
const SPEED := 130.0
## How far above the finger a carried thing floats, in screen pixels.
const FLOAT := 40.0
const TAP := 10.0
const ZOOM := 2
const HINTS := {
	GameInput.AimMode.KEYS: "WASD move   Q / E choose   Enter place, pick up   Delete remove   Esc cancel",
	GameInput.AimMode.MOUSE: "Wheel choose   Left click place, pick up   Right click remove   WASD look around",
	GameInput.AimMode.STICK: "Stick move   LB / RB choose   A place, pick up   X remove   B cancel",
	GameInput.AimMode.TOUCH: "Drag to move, tap a thing to pick it up",
}

## Set by the world when you're in the base; null anywhere else.
var builder: BaseBuilder
## What you are about to place, by its kind.
var kind := Placeables.MAKER
## Where you point, in world pixels.
var cursor := Vector2.ZERO
## The thing you picked up to move (null = none).
var carrying: Placed
## The thing you point at (null = none).
var hover: Placed
## Why it can't go where you point ("" = it can).
var reason := ""

var _armed := false
var _closing := false
var _ghost: BuildGhost
var _view: Node2D
## From where you took a thing to where it stands, so it doesn't jump.
var _grab := Vector2.ZERO
var _mouse := Vector2.ZERO
var _mouse_held := false
var _place_finger := -1
var _drag_finger := -1
var _drag_from := Vector2.ZERO
var _drag_at := Vector2.ZERO
var _dragging := false
## The spot painted last, so holding the button lays each tile once.
var _painted := Vector2.INF
var _asked := []
var _shake := 0.0
var _icons := {}


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false


# --- opening and closing ---

func open(start_with := "") -> void:
	if visible or _closing or builder == null or get_tree().paused:
		return
	visible = true
	_armed = false
	carrying = null
	hover = null
	_forget_fingers()
	if start_with != "":
		kind = start_with
	if kind not in entries():
		kind = entries()[0]
	Engine.time_scale = 1.0
	get_tree().paused = true
	var world := builder.world
	cursor = world.player.global_position + Vector2(0, -8)
	_mouse = get_viewport().get_mouse_position()
	_view = Node2D.new()
	_view.position = world.player.global_position
	_view.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	world.add_child(_view)
	_ghost = BuildGhost.new()
	_ghost.process_mode = Node.PROCESS_MODE_ALWAYS
	world.add_child(_ghost)
	_run_while_paused(true)
	_aim_camera(_view, ZOOM)
	_show_others(false)
	Sound.play("rustle", -4.0)


func close() -> void:
	if not visible:
		return
	_put_back()
	visible = false
	_closing = true
	builder.seat_people()
	builder.free_player()
	_run_while_paused(false)
	_aim_camera(builder.world.player, 3)
	_ghost.queue_free()
	_view.queue_free()
	Sound.play("rustle", -6.0)


## The camera, flying dust and the counters go on while the game stands still.
func _run_while_paused(on: bool) -> void:
	var mode := Node.PROCESS_MODE_ALWAYS if on else Node.PROCESS_MODE_INHERIT
	for node: Node in [builder.world.camera, builder.world.debris, builder.world.goals]:
		node.process_mode = mode
	builder.world.goals.building = on


func _aim_camera(at: Node2D, zoom_level: int) -> void:
	var camera := builder.world.camera
	var from := camera.zoom
	camera.target = at
	camera.zoom_level = zoom_level
	camera.zoom = from
	var tw := camera.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(camera, "zoom", Vector2(zoom_level, zoom_level), 0.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)


func _show_others(on: bool) -> void:
	var touch := get_parent().get_node_or_null("TouchControls")
	if touch:
		touch.release_all()
		touch.visible = on and touch.should_show()
	var hud := get_parent().get_node_or_null("Hud")
	if hud:
		hud.visible = on


func _any_button_held() -> bool:
	return _mouse_held or ["build", "build_place", "build_remove", "menu_back", "interact", "attack", "attack_heavy",
		"attack_aoe", "dash"].any(Input.is_action_pressed)


# --- the bar ---

## What the bar offers: the things to build, more land, and ruins you took
## away and could put back.
func entries() -> Array[String]:
	var out: Array[String] = []
	for k: String in Placeables.DATA:
		if Placeables.is_building(k) and Progress.has_built(k):
			continue
		if Placeables.is_ruin(k) and Progress.count(k) >= BaseLand.ruin_count(k):
			continue
		if Placeables.is_ruin(k) and LAND not in out and Progress.land < BaseLand.SIZES.size() - 1:
			out.append(LAND)
		out.append(k)
	if LAND not in out and Progress.land < BaseLand.SIZES.size() - 1:
		out.append(LAND)
	return out


func choose(which: String) -> void:
	_put_back()
	if which != kind:
		Sound.play("step_stone", -10.0)
	kind = which
	_painted = Vector2.INF


func _step(by: int) -> void:
	var all := entries()
	choose(all[posmod(all.find(kind) + by, all.size())])


# --- doing things ---

## Where the thing in hand would stand.
func spot() -> Vector2:
	return Placeables.snap(_in_hand(), cursor + (_grab if carrying else Vector2.ZERO))


func _in_hand() -> String:
	return carrying.kind if carrying else kind


## The main button: puts down what you carry, picks up what you point at,
## clears forest, or places something new.
func act() -> void:
	_look()
	if carrying:
		var why := builder.move(carrying, spot())
		if why == "":
			carrying = null
		_tell(why)
	elif hover:
		pick_up(hover)
	elif kind == LAND:
		_tell(builder.clear_forest())
	else:
		_painted = spot()
		_tell(builder.place(kind, spot()))
	if kind not in entries():
		kind = entries()[0]
	_asked = []


func pick_up(thing: Placed) -> void:
	carrying = thing
	hover = null
	if GameInput.aim_mode == GameInput.AimMode.MOUSE:
		_grab = thing.at - cursor
	else:
		_grab = Vector2.ZERO
		cursor = thing.at
	builder.show_thing(thing, false)
	Sound.play("knock", -8.0)
	Haptics.pulse(0.2, 0.06)


## Takes away what you carry or point at, or lifts the paving there.
func remove_here() -> void:
	_look()
	var thing := carrying if carrying else hover
	if thing:
		if builder.remove(thing):
			carrying = null
		else:
			_tell("Buildings can only be moved")
	elif not builder.rules().area.has_point(cursor) or not builder.pave(Vector2i((cursor / 16.0).floor()), false):
		Sound.play("fizzle", -8.0)
	_asked = []


## Puts back what you carry; with empty hands it closes building mode.
func cancel() -> void:
	if carrying:
		_put_back()
	else:
		close()


func _put_back() -> void:
	if carrying:
		builder.show_thing(carrying, true)
		carrying = null
		_asked = []


func _tell(why: String) -> void:
	if why != "":
		_shake = 1.0
		reason = why
		Sound.play("fizzle", -4.0)


## While the button stays down, fences and paving go on tile by tile.
func _paint() -> void:
	if carrying or not Placeables.get_def(kind).get("paint", false) or _painted == Vector2.INF or spot() == _painted:
		return
	_painted = spot()
	if builder.problem(kind, _painted) == "":
		builder.place(kind, _painted)
		_asked = []


## Finds out what you point at and whether the thing in hand fits there.
func _look() -> void:
	hover = null
	if not carrying:
		hover = builder.thing_at(cursor)
		# Paving goes right up to things, so only their foot counts as them.
		if hover and kind == Placeables.PAVING and cursor.y < hover.at.y - 10.0:
			hover = null
	var asked := [_in_hand(), spot(), carrying]
	if asked == _asked:
		return
	_asked = asked
	if carrying:
		reason = builder.rules().problem(carrying.kind, spot(), carrying)
	elif kind == LAND:
		reason = Progress.land_locked()
	else:
		reason = builder.problem(kind, spot())


func _process(delta: float) -> void:
	if _closing:
		if not _any_button_held():
			_closing = false
			get_tree().paused = false
			_show_others(true)
		return
	if not visible:
		if builder and not get_tree().paused and Input.is_action_just_pressed("build"):
			open()
		return
	_shake = maxf(0.0, _shake - delta * 4.0)
	queue_redraw()
	_move_pointer(delta)
	if not _armed:
		_armed = not _any_button_held()
	elif Input.is_action_just_pressed("build"):
		close()
	elif Input.is_action_just_pressed("menu_back"):
		cancel()
	elif Input.is_action_just_pressed("build_place"):
		act()
	elif Input.is_action_just_pressed("build_remove"):
		remove_here()
	elif Input.is_action_just_pressed("stance_next"):
		_step(1)
	elif Input.is_action_just_pressed("stance_prev"):
		_step(-1)
	elif _mouse_held or _place_finger != -1 or Input.is_action_pressed("build_place"):
		_paint()
	else:
		_painted = Vector2.INF
	if visible:
		_look()
		_ghost.kind = "" if kind == LAND and not carrying else _in_hand()
		_ghost.land = kind == LAND and not carrying
		_ghost.at = spot()
		_ghost.fits = reason == ""
		_ghost.hover = hover


# --- pointing ---

func _to_world(screen: Vector2) -> Vector2:
	return get_viewport().canvas_transform.affine_inverse() * screen


func _move_pointer(delta: float) -> void:
	var push := Input.get_vector("move_left", "move_right", "move_up", "move_down") * SPEED * delta
	var land := builder.rules().area
	match GameInput.aim_mode:
		GameInput.AimMode.MOUSE:
			_view.position += push * 1.5 + _edge_push(_mouse) * delta
			cursor = _to_world(_mouse)
		GameInput.AimMode.TOUCH:
			if _dragging:
				_view.position += _edge_push(_drag_at) * delta
				cursor = _to_world(_drag_at - Vector2(0, FLOAT))
		_:
			cursor += push
			var room := size / float(ZOOM) * 0.22
			_view.position = _view.position.clamp(cursor - room, cursor + room)
	cursor = cursor.clamp(land.position - Vector2(24, 24), land.end + Vector2(24, 24))
	_view.position = _view.position.clamp(land.position, land.end)


## Near the edge of the screen, the view moves on.
func _edge_push(at: Vector2) -> Vector2:
	if bar_rect().grow(8.0).has_point(at) or not Rect2(Vector2.ZERO, size).has_point(at):
		return Vector2.ZERO
	var out := Vector2.ZERO
	var edge := 34.0
	out.x = maxf(0.0, at.x - size.x + edge) - maxf(0.0, edge - at.x)
	out.y = maxf(0.0, at.y - size.y + edge) - maxf(0.0, edge - at.y)
	return out / edge * SPEED * 1.5


func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_mouse = event.position
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_mouse_held = false
	if not visible:
		return
	if event is InputEventMouseButton and event.pressed and _armed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_mouse_held = true
			if not _press_button(event.position):
				cursor = _to_world(event.position)
				act()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			cursor = _to_world(event.position)
			remove_here()
	elif event is InputEventScreenTouch:
		if event.pressed:
			touch_down(event.index, event.position)
		else:
			touch_up(event.index)
	elif event is InputEventScreenDrag:
		touch_drag(event.index, event.position)


## DONE and the bar, for mouse and touch alike.
func _press_button(at: Vector2) -> bool:
	if done_rect().grow(4.0).has_point(at):
		close()
		return true
	var shown := _shown_entries()
	for i in shown.size():
		if slot_rect(i).has_point(at):
			choose(shown[i])
			return true
	return bar_rect().has_point(at)


func touch_down(index: int, at: Vector2) -> void:
	if _press_button(at):
		return
	if at.distance_to(place_center()) < PLACE_RADIUS * 1.2:
		_place_finger = index
		act()
	elif at.distance_to(remove_center()) < SMALL_RADIUS * 1.2:
		remove_here()
	elif at.distance_to(cancel_center()) < SMALL_RADIUS * 1.2:
		cancel()
	elif _drag_finger == -1:
		_drag_finger = index
		_drag_from = at
		_drag_at = at
		_dragging = false


func touch_drag(index: int, at: Vector2) -> void:
	if index == _drag_finger:
		_drag_at = at
		_dragging = _dragging or at.distance_to(_drag_from) > TAP


func touch_up(index: int) -> void:
	if index == _place_finger:
		_place_finger = -1
		_painted = Vector2.INF
	if index != _drag_finger:
		return
	_drag_finger = -1
	if not _dragging:
		cursor = _to_world(_drag_from)
		var thing := builder.thing_at(cursor)
		if thing and not carrying:
			pick_up(thing)
	_dragging = false


func _forget_fingers() -> void:
	_mouse_held = false
	_place_finger = -1
	_drag_finger = -1
	_dragging = false
	_painted = Vector2.INF
	_asked = []


# --- how it looks ---

func bar_rect() -> Rect2:
	var w := SLOT.x * mini(SLOTS_SHOWN, entries().size())
	return Rect2(floorf((size.x - w) / 2.0), size.y - SLOT.y - 6.0, w, SLOT.y)


## The part of the bar around the chosen entry.
func _shown_entries() -> Array[String]:
	var all := entries()
	var first := clampi(all.find(kind) - SLOTS_SHOWN / 2, 0, maxi(0, all.size() - SLOTS_SHOWN))
	return all.slice(first, first + SLOTS_SHOWN)


func slot_rect(i: int) -> Rect2:
	return Rect2(bar_rect().position + Vector2(i * SLOT.x, 0), SLOT)


func done_rect() -> Rect2:
	return Rect2(8, 60, 58, 34)


func place_center() -> Vector2:
	return Vector2(size.x - 56.0, size.y - 58.0)


func remove_center() -> Vector2:
	return Vector2(size.x - 40.0, size.y - 132.0)


func cancel_center() -> Vector2:
	return Vector2(size.x - 100.0, size.y - 118.0)


static func title_of(which: String) -> String:
	return "Clear forest" if which == LAND else str(Placeables.get_def(which)["name"])


func cost_of(which: String) -> Dictionary:
	return BaseLand.SIZES[Progress.land + 1]["cost"] if which == LAND else Placeables.get_def(which)["cost"]


## The line over the bar: what you have in hand or point at, and the reason
## if it can't be done.
func message() -> PackedStringArray:
	if carrying:
		return PackedStringArray(["Moving: " + title_of(carrying.kind), reason])
	if hover:
		return PackedStringArray(["%s: pick it up%s" % [title_of(hover.kind),
			"" if Placeables.is_building(hover.kind) else " or remove it"], ""])
	var cost := cost_of(kind)
	return PackedStringArray(["%s: %s" % [title_of(kind), "free" if cost.is_empty() else Placeables.list_text(cost)], reason])


func _draw() -> void:
	var font := ThemeDB.fallback_font
	_text(font, Vector2(8, 20), "Building", 16, GOLD)
	_text(font, Vector2(8, 34), HINTS[GameInput.aim_mode], 8, Color(1, 1, 1, 0.8))
	var done := done_rect()
	draw_rect(done, INK)
	draw_rect(done, Color(CREAM, 0.6), false, 1.0)
	var touch := GameInput.aim_mode == GameInput.AimMode.TOUCH
	draw_string(font, done.position + Vector2(0, 21), "DONE" if touch else "Done (%s)" % GameInput.build_button(),
		HORIZONTAL_ALIGNMENT_CENTER, done.size.x, 12 if touch else 9, CREAM)
	_draw_bar(font)
	if touch:
		_draw_touch_buttons(font)


func _draw_bar(font: Font) -> void:
	var bar := bar_rect()
	draw_rect(bar.grow(3.0), INK)
	var shown := _shown_entries()
	for i in shown.size():
		var r := slot_rect(i).grow(-2.0)
		var which := shown[i]
		var on := which == kind and carrying == null
		draw_rect(r, Color(1, 1, 1, 0.2 if on else 0.06))
		if on:
			draw_rect(r, GOLD, false, 1.5)
		var locked := Progress.land_locked() if which == LAND else Progress.locked(which)
		_draw_icon(which, r.grow(-4.0), Color(1, 1, 1, 1.0 if locked == "" else 0.35))
	var all := entries()
	if shown[0] != all[0]:
		draw_string(font, bar.position + Vector2(-14, 27), "<", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, CREAM)
	if shown[-1] != all[-1]:
		draw_string(font, bar.position + Vector2(bar.size.x + 6, 27), ">", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, CREAM)
	var lines := message()
	var text := lines[0] + ("   " + lines[1] if lines[1] != "" else "")
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	var x := (size.x - w) / 2.0 + sin(_shake * 18.0) * 4.0 * _shake
	draw_rect(Rect2(x - 7, bar.position.y - 24, w + 14, 18), INK)
	draw_string(font, Vector2(x, bar.position.y - 11), lines[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color.WHITE)
	if lines[1] != "":
		draw_string(font, Vector2(x + w - font.get_string_size(lines[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x,
			bar.position.y - 11), lines[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, RED)


func _draw_icon(which: String, box: Rect2, c: Color) -> void:
	if which == Placeables.PAVING:
		draw_texture_rect_region(preload("res://art/path.png"), Rect2(box.get_center() - Vector2(12, 12), Vector2(24, 24)),
			Rect2(48, 48, 16, 16), c)
		return
	var prop := "tree_pine" if which == LAND else "fence_h" if which == "fence" else Placeables.prop_of(which)
	# Kept, or a picture nothing else uses would be gone before it is drawn.
	var picture: Texture2D = _icons.get_or_add(prop, load("res://art/%s.png" % PropLibrary.get_def(prop)["tex"]))
	var fit := minf(2.0, minf(box.size.x / picture.get_width(), box.size.y / picture.get_height()))
	var s := picture.get_size() * fit
	draw_texture_rect(picture, Rect2(box.get_center() - s / 2.0, s), false, c)


func _draw_touch_buttons(font: Font) -> void:
	var can := hover != null or reason == ""
	_round_button(font, place_center(), PLACE_RADIUS, "TAKE" if hover and not carrying else "PLACE",
		Color(0.4, 0.66, 0.32) if can else Color(0.35, 0.33, 0.42), 13)
	_round_button(font, remove_center(), SMALL_RADIUS, "REMOVE", Color(0.79, 0.28, 0.31), 8)
	_round_button(font, cancel_center(), SMALL_RADIUS, "CANCEL", Color(0.35, 0.33, 0.42), 8)


func _round_button(font: Font, at: Vector2, radius: float, text: String, c: Color, fs: int) -> void:
	draw_circle(at, radius, Color(c, 0.75))
	draw_arc(at, radius, 0, TAU, 32, Color(1, 1, 1, 0.7), 2.0)
	draw_string(font, at + Vector2(-radius, fs * 0.4), text, HORIZONTAL_ALIGNMENT_CENTER, radius * 2.0, fs, Color.WHITE)


func _text(font: Font, pos: Vector2, text: String, fs: int, c: Color) -> void:
	draw_string(font, pos + Vector2(1, 1), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.1, 0.07, 0.15, 0.85))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, c)
