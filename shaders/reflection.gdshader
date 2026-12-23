// A person or tree mirrored in the water in front of it: the same picture
// upside down, rippling, and only where there is water.
shader_type canvas_item;
render_mode unshaded;

// The map's water, one pixel per art pixel (red = water).
global uniform sampler2D water_map : filter_nearest, repeat_disable;
global uniform vec2 field_size;

// Height of the bank between the feet and the water, in pixels.
uniform float bank = 5.0;

varying vec2 world;
varying float height;

void vertex() {
	height = -VERTEX.y;
	VERTEX.y = -VERTEX.y + bank;
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 p = floor(world);
	float wobble = sin(p.y * 0.9 + TIME * 2.6) * (0.4 + height * 0.02);
	vec4 c = texture(TEXTURE, UV + vec2(round(wobble) * TEXTURE_PIXEL_SIZE.x, 0.0));
	float in_water = textureLod(water_map, (p + 0.5) / field_size, 0.0).r;
	float broken = step(0.18, fract(p.y * 0.25 + sin(TIME * 0.9 + p.y) * 0.1));
	float fade = clamp(1.0 - height / 70.0, 0.25, 1.0);
	COLOR = vec4(mix(c.rgb, vec3(0.12, 0.24, 0.46), 0.45), step(0.5, c.a) * in_water * 0.55 * fade * broken);
}
