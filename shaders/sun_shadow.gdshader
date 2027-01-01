// Draws a thing's shadow into the shade map: its own picture, laid flat on
// the ground away from the sun.
shader_type canvas_item;
render_mode unshaded, blend_add;
#include "wind.gdshaderinc"

// Which way and how far shadows fall, per pixel of height.
global uniform vec2 sun_slope;

// Per-shadow values travel in the sprite's own colour, because per-sprite
// shader values run out after a few hundred things:
// red = how high above the ground it is / 64, green = how much it sways.

void vertex() {
	float lift = COLOR.r * 64.0;
	float sway = COLOR.g;
	vec2 feet = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy;
	float h = max(0.0, -VERTEX.y);
	float top = pow(clamp(h / 60.0, 0.0, 1.0), 1.4);
	float x = VERTEX.x + wind_lean(feet, TIME) * sway * 1.6 * top;
	h += lift;
	VERTEX = vec2(x + h * sun_slope.x, h * sun_slope.y);
}

// How much of this pixel the shadow covers. The picture is squashed flat, so
// several of its rows land in one pixel; picking just one of them would make
// the edges jump about with every small movement.
void fragment() {
	vec2 down = dFdy(UV);
	float cover = 0.0;
	for (int y = 0; y < 4; y++) {
		vec2 at = UV + down * (float(y) - 1.5) * 0.25;
		cover += step(0.5, textureLod(TEXTURE, at, 0.0).a);
	}
	COLOR = vec4(1.0, 0.0, 0.0, cover / 4.0);
}
