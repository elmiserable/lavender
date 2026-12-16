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
##   sway     - how much it leans in the wind (leaves, grass)
##   fade     - [x, y, w, h] area (relative to the position) where the
##              player standing behind it makes it see-through
##   flat     - true = lies on the ground, never drawn over characters
##   lights   - list of [x, y, scale]: warm lights that turn on at night
##   glows    - list of [x, y, texture]: pictures that fade in at night

const DATA := {
	"tree_oak": {"tex": "tree_oak", "anchor": Vector2(24, 59), "shadow": [34, 10], "shadow_x": 3,
		"solid": [10, 5], "sway": 0.8, "fade": [-22, -62, 44, 46]},
	"tree_oak2": {"tex": "tree_oak2", "anchor": Vector2(24, 59), "shadow": [34, 10], "shadow_x": 3,
		"solid": [10, 5], "sway": 0.8, "fade": [-22, -62, 44, 46]},
	"tree_pine": {"tex": "tree_pine", "anchor": Vector2(16, 56), "shadow": [22, 8], "shadow_x": 2,
		"solid": [6, 4], "sway": 0.5, "fade": [-14, -56, 28, 46]},
	"bush": {"tex": "bush", "anchor": Vector2(13, 18), "shadow": [24, 7], "solid": [16, 5], "sway": 0.4},
	"bush_berry": {"tex": "bush_berry", "anchor": Vector2(13, 18), "shadow": [24, 7], "solid": [16, 5], "sway": 0.4},
	"rock": {"tex": "rock", "anchor": Vector2(11, 15), "shadow": [22, 6], "solid": [16, 6]},
	"rock_small": {"tex": "rock_small", "anchor": Vector2(6, 9), "shadow": [12, 4], "solid": [8, 3]},
	"stump": {"tex": "stump", "anchor": Vector2(9, 13), "shadow": [16, 5], "solid": [12, 5]},
	"lavender": {"tex": "lavender", "anchor": Vector2(9, 19), "shadow": [14, 4], "sway": 1.0},
	"crop_cabbage": {"tex": "crop_cabbage", "anchor": Vector2(7, 11), "shadow": [12, 4]},
	"crop_sprout": {"tex": "crop_sprout", "anchor": Vector2(5, 9), "sway": 0.6},
	"fence_h": {"tex": "fence_h", "anchor": Vector2(3, 15), "solid_rect": [-2, -3, 18, 4]},
	"fence_v": {"tex": "fence_v", "anchor": Vector2(3, 15), "solid_rect": [-2, -16, 4, 18]},
	"fence_post": {"tex": "fence_post", "anchor": Vector2(3, 15), "solid": [4, 3]},
	"lamp": {"tex": "lamp", "anchor": Vector2(6, 32), "shadow": [10, 4], "solid": [4, 3],
		"lights": [[0, -26, 1.1]]},
	"crate": {"tex": "crate", "anchor": Vector2(8, 15), "shadow": [16, 5], "solid": [14, 6]},
	"barrel": {"tex": "barrel", "anchor": Vector2(7, 17), "shadow": [14, 5], "solid": [12, 5]},
	"house": {"tex": "house", "anchor": Vector2(48, 92), "shadow": [96, 12], "shadow_x": 4,
		"solid_rect": [-42, -28, 84, 28], "fade": [-48, -92, 96, 70],
		"lights": [[-23, -14, 1.3], [23, -14, 1.3]],
		"glows": [[-30, -30, "window_glow"], [16, -30, "window_glow"]]},
	"flowers0": {"tex": "flowers0", "anchor": Vector2(5, 7), "flat": true, "sway": 0.4},
	"flowers1": {"tex": "flowers1", "anchor": Vector2(5, 7), "flat": true, "sway": 0.4},
	"flowers2": {"tex": "flowers2", "anchor": Vector2(5, 7), "flat": true, "sway": 0.4},
	"flowers3": {"tex": "flowers3", "anchor": Vector2(5, 7), "flat": true, "sway": 0.4},
	"tuft": {"tex": "tuft", "anchor": Vector2(5, 7), "flat": true, "sway": 0.7},
}


static func has(kind: String) -> bool:
	return DATA.has(kind)


static func get_def(kind: String) -> Dictionary:
	return DATA[kind]
