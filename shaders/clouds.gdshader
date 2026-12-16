// Soft cloud shadows drifting across the whole farm. They pass over the
// ground and the objects alike, which sells the depth of the scene.
shader_type canvas_item;

uniform float strength = 0.16;
uniform vec2 wind = vec2(6.0, 2.5);
uniform vec3 shade : source_color = vec3(0.12, 0.1, 0.28);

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
	vec2 p = (floor(world_pos) - wind * TIME) * 0.012;
	float n = noise(p) * 0.6 + noise(p * 2.3 + 7.0) * 0.3 + noise(p * 5.1) * 0.1;
	float a = smoothstep(0.56, 0.62, n) * 0.6 + smoothstep(0.62, 0.7, n) * 0.4;
	COLOR = vec4(shade, a * strength);
}
