// Moving glints on open water. Only touches the deep-blue pixels, so the
// banks and the foam line stay as drawn.
shader_type canvas_item;

uniform vec3 glint : source_color = vec3(0.78, 0.94, 0.95);
uniform vec3 trough : source_color = vec3(0.78, 0.84, 1.0);

varying vec2 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 c = COLOR; // already the texture colour times the node colour
	float is_water = step(0.12, c.b - c.r) * step(c.r, 0.3);
	vec2 p = floor(world_pos);
	float a = sin(p.x * 0.31 + p.y * 0.83 + TIME * 1.7);
	float b = sin(p.x * 0.11 - p.y * 0.23 - TIME * 0.8);
	float wave = a * b;
	float spark = step(0.93, wave) * step(0.5, fract(p.x * 0.5)) * step(0.5, fract(p.y * 0.25 + p.x * 0.125));
	vec3 col = c.rgb;
	col = mix(col, col * trough, is_water * step(wave, -0.55));
	col = mix(col, glint, is_water * spark * 0.8);
	COLOR = vec4(col, c.a);
}
