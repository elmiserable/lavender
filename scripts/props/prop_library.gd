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
	"house_wood": {"tex": "house_wood", "anchor": Vector2(38, 87), "shadow": [76, 12], "shadow_x": 4,
		"solid_rect": [-33, -26, 66, 26], "fade": [-38, -88, 76, 66]},
	"house_stone": {"tex": "house_stone", "anchor": Vector2(46, 93), "shadow": [92, 12], "shadow_x": 4,
		"solid_rect": [-41, -28, 82, 28], "fade": [-46, -94, 92, 70]},
	"house_big": {"tex": "house_big", "anchor": Vector2(48, 121), "shadow": [96, 12], "shadow_x": 4,
		"solid_rect": [-43, -28, 86, 28], "fade": [-48, -122, 96, 98]},
	"map_table": {"tex": "map_table", "shadow": [34, 8], "solid": [30, 10]},
	"map_post": {"tex": "map_post", "shadow": [14, 5], "solid": [6, 4]},
	"plot": {"tex": "plot", "anchor": Vector2(48, 32), "flat": true},
	"plot_sign": {"tex": "plot_sign", "shadow": [12, 4], "solid": [4, 3]},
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
