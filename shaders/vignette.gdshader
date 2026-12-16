// Darkens the screen corners a little to pull the eye to the middle.
shader_type canvas_item;

uniform float strength = 0.3;
uniform vec3 tint : source_color = vec3(0.1, 0.06, 0.18);

void fragment() {
	vec2 d = (UV - 0.5) * vec2(1.0, 0.8);
	float v = smoothstep(0.32, 0.75, length(d));
	COLOR = vec4(tint, v * strength);
}
