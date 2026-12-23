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

void fragment() {
	COLOR = vec4(1.0, 0.0, 0.0, step(0.5, texture(TEXTURE, UV).a));
}
