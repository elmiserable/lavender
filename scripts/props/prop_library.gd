class_name PropLibrary
extends RefCounted
## Every placeable object in one list. To add a new object: draw its PNG,
## then add an entry here. Fields (all optional except tex):
##   tex      - picture in art/
##   anchor   - the pixel in the picture that sits on the object's position
##              (its feet). Default: bottom-centre of the picture.
##   shadow   - [width, height] of the oval shadow, or omit for none
##   shadow_x - shift the shadow sideways (light comes from the top-left)
##   solid    - [width, height] of the blocking box at the feet
##   solid_rect, solids - the same as [x, y, w, h], one or several, relative
##              to the position
##   sway     - how much it leans in the wind (leaves, grass)
##   fade     - [x, y, w, h] area (relative to the position) where the
##              player standing behind it makes it see-through
##   flat     - true = lies on the ground, never drawn over characters
##   plant    - true = grass or flowers: parts around walkers, burns, grows back
##   frames   - how many variants the picture holds side by side
## Things you can push around (crates, barrels, loose rocks) are in
## LooseBody.KINDS instead. A picture with a normal map next to it
## (<name>_n.png, from tools/art/normals.py) is shaded by lights.

const DATA := {
	"tree_oak": {"tex": "tree_oak", "anchor": Vector2(24, 59), "shadow": [34, 10], "shadow_x": 3,
		"solid": [10, 5], "sway": 0.8, "fade": [-22, -62, 44, 46]},
	"tree_oak2": {"tex": "tree_oak2", "anchor": Vector2(24, 59), "shadow": [34, 10], "shadow_x": 3,
		"solid": [10, 5], "sway": 0.8, "fade": [-22, -62, 44, 46]},
	"tree_pine": {"tex": "tree_pine", "anchor": Vector2(16, 56), "shadow": [22, 8], "shadow_x": 2,
		"solid": [6, 4], "sway": 0.5, "fade": [-14, -56, 28, 46]},
	"bush": {"tex": "bush", "anchor": Vector2(13, 18), "shadow": [24, 7], "solid": [16, 5], "sway": 0.4},
	"bush_berry": {"tex": "bush_berry", "anchor": Vector2(13, 18), "shadow": [24, 7], "solid": [16, 5], "sway": 0.4},
	"stump": {"tex": "stump", "anchor": Vector2(9, 13), "shadow": [16, 5], "solid": [12, 5]},
	"lavender": {"tex": "lavender", "anchor": Vector2(9, 19), "shadow": [14, 4], "sway": 1.0},
	"fence_h": {"tex": "fence_h", "anchor": Vector2(3, 15), "solid_rect": [-2, -3, 18, 4]},
	"fence_v": {"tex": "fence_v", "anchor": Vector2(3, 15), "solid_rect": [-2, -16, 4, 18]},
	"fence_post": {"tex": "fence_post", "anchor": Vector2(3, 15), "solid": [4, 3]},
	"lamp": {"tex": "lamp", "anchor": Vector2(6, 32), "shadow": [10, 4], "solid": [4, 3]},
	"house": {"tex": "house", "anchor": Vector2(48, 106), "shadow": [96, 12], "shadow_x": 4,
		"solid_rect": [-42, -28, 84, 28], "fade": [-48, -106, 96, 84]},
	"decoration_maker": {"tex": "decoration_maker", "anchor": Vector2(42, 87), "shadow": [84, 12], "shadow_x": 4,
		"solid_rect": [-36, -26, 72, 26], "fade": [-42, -88, 84, 64]},
	# Old walls. A gap in the middle is a doorway you can walk through.
	"ruin1": {"tex": "ruin1", "shadow": [96, 8], "solids": [[-46, -9, 37, 9], [9, -9, 37, 9]], "fade": [-48, -46, 96, 34]},
	"ruin2": {"tex": "ruin2", "shadow": [110, 8], "solids": [[-53, -9, 44, 9], [9, -9, 44, 9]], "fade": [-55, -56, 110, 44]},
	"ruin3": {"tex": "ruin3", "shadow": [70, 8], "solid": [66, 9]},
	"ruin4": {"tex": "ruin4", "shadow": [60, 8], "solid": [56, 9]},
	"ruin5": {"tex": "ruin5", "shadow": [60, 8], "solids": [[-28, -9, 19, 9], [9, -9, 19, 9]]},
	"ruin6": {"tex": "ruin6", "shadow": [80, 8], "solids": [[-38, -9, 29, 9], [9, -9, 29, 9]]},
	"ruin7": {"tex": "ruin7", "shadow": [54, 8], "solid": [50, 9]},
	"pillar1": {"tex": "pillar1", "shadow": [16, 6], "solid": [12, 6]},
	"pillar2": {"tex": "pillar2", "shadow": [16, 6], "solid": [12, 6]},
	"pillar3": {"tex": "pillar3", "shadow": [16, 6], "solid": [12, 6]},
	"bench": {"tex": "bench", "shadow": [30, 6], "solid": [28, 6]},
	"statue": {"tex": "statue", "shadow": [22, 7], "solid": [18, 8]},
	"map_table": {"tex": "map_table", "shadow": [34, 8], "solid": [30, 10]},
	"map_post": {"tex": "map_post", "shadow": [14, 5], "solid": [6, 4]},
	"flowers0": {"tex": "flowers0", "anchor": Vector2(5, 7), "flat": true, "plant": true, "sway": 0.4},
	"flowers1": {"tex": "flowers1", "anchor": Vector2(5, 7), "flat": true, "plant": true, "sway": 0.4},
	"flowers2": {"tex": "flowers2", "anchor": Vector2(5, 7), "flat": true, "plant": true, "sway": 0.4},
	"flowers3": {"tex": "flowers3", "anchor": Vector2(5, 7), "flat": true, "plant": true, "sway": 0.4},
	"tuft": {"tex": "tuft", "anchor": Vector2(5, 7), "flat": true, "plant": true, "sway": 0.7},
	"grass_tall": {"tex": "grass_tall", "anchor": Vector2(7, 14), "frames": 4, "plant": true, "sway": 1.0},
}


static func has(kind: String) -> bool:
	return DATA.has(kind) or LooseBody.KINDS.has(kind)


static func get_def(kind: String) -> Dictionary:
	return DATA.get(kind, {})


## The blocking boxes of a kind, relative to its position.
static func boxes(kind: String) -> Array[Rect2]:
	var def := get_def(kind)
	var out: Array[Rect2] = []
	if def.has("solid"):
		var s: Array = def["solid"]
		out.append(Rect2(-s[0] / 2.0, -s[1], s[0], s[1]))
	var rects: Array = def.get("solids", [def["solid_rect"]] if def.has("solid_rect") else [])
	for r in rects:
		out.append(Rect2(r[0], r[1], r[2], r[3]))
	return out


## Where the picture is, relative to the position.
static func picture(kind: String) -> Rect2:
	var def := get_def(kind)
	var size := Look.texture(def["tex"]).get_size()
	var anchor: Vector2 = def.get("anchor", Vector2(size.x / 2.0, size.y - 1))
	return Rect2(-anchor, size)
