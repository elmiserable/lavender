class_name BuildGhost
extends Node2D
## What building mode draws in the world: the see-through picture of the
## thing you are about to place, a frame around the one you point at, and
## the edge of your land.

const FITS := Color(0.55, 1.0, 0.55)
const BLOCKED := Color(1.0, 0.42, 0.4)
const GOLD := Color(1.0, 0.89, 0.63)

## What to show ("" = nothing), where, and whether it fits there.
var kind := ""
var at := Vector2.ZERO
var fits := true
## The thing you point at (null = none).
var hover: Placed
## Shows the land you would get next.
var land := false


func _init() -> void:
	z_index = 12
	material = Look.plain()
	light_mask = 0
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	draw_rect(BaseLand.area_px(Progress.land), Color(GOLD, 0.35), false, 1.0)
	if land and Progress.land < BaseLand.SIZES.size() - 1:
		var next := BaseLand.area_px(Progress.land + 1)
		draw_rect(next, Color(FITS if fits else BLOCKED, 0.16))
		draw_rect(next, Color(FITS if fits else BLOCKED, 0.9), false, 2.0)
	if hover:
		var box := PropLibrary.picture(Placeables.prop_of(hover.kind))
		_picture(hover.kind, hover.at, Color(1.0, 0.95, 0.7, 0.45))
		_corners(Rect2(box.position + hover.at, box.size).grow(2.0))
		return
	if kind == "":
		return
	var c := FITS if fits else BLOCKED
	if kind == Placeables.PAVING:
		var tile := Rect2(at - Vector2(8, 8), Vector2(16, 16))
		draw_rect(tile, Color(c, 0.4))
		draw_rect(tile, c, false, 1.0)
		return
	for r in Placement.solids(kind, at, []):
		draw_rect(r.grow(1.0), Color(c, 0.35))
	_picture(kind, at, Color(c, 0.75))


func _picture(what: String, where: Vector2, c: Color) -> void:
	var prop := Placeables.prop_of(what)
	draw_texture(Look.texture(PropLibrary.get_def(prop)["tex"]), PropLibrary.picture(prop).position + where, c)


func _corners(r: Rect2) -> void:
	for corner in 4:
		var side := Vector2(-1.0 if corner % 2 else 1.0, -1.0 if corner > 1 else 1.0)
		var p := Vector2(r.end.x if corner % 2 else r.position.x, r.end.y if corner > 1 else r.position.y)
		draw_line(p, p + Vector2(side.x * 6.0, 0), GOLD, 1.5)
		draw_line(p, p + Vector2(0, side.y * 6.0), GOLD, 1.5)
