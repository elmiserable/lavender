// Breaks up the repeating grass tiles with big, soft patches of warmer and
// cooler colour that follow the world, not the 16px tile grid.
shader_type canvas_item;

uniform vec3 warm : source_color = vec3(1.1, 1.07, 0.88);
uniform vec3 cool : source_color = vec3(0.9, 0.97, 1.0);
uniform float scale = 0.018;

varying vec2 world_pos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x),
		mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 c = COLOR; // already the texture colour times the node colour
	vec2 p = floor(world_pos) * scale;
	float n = noise(p) * 0.65 + noise(p * 2.7 + 13.0) * 0.35;
	// Three flat steps instead of a smooth blend keeps the pixel-art look.
	float step_n = floor(n * 3.0) / 2.0;
	vec3 tint = mix(cool, warm, step_n);
	COLOR = vec4(c.rgb * tint, c.a);
}
