// Soft cloud shadows drifting across the map. Drawn into the shade map, so
// they take away sunlight from the ground and from everything standing on it.
shader_type canvas_item;
render_mode unshaded, blend_add;
#include "noise.gdshaderinc"

uniform float strength = 0.55;
uniform vec2 drift = vec2(6.0, 2.5);

varying vec2 world;


void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 p = (floor(world) - drift * TIME) * 0.012;
	float n = noise(p) * 0.6 + noise(p * 2.3 + 7.0) * 0.3 + noise(p * 5.1) * 0.1;
	float a = smoothstep(0.56, 0.62, n) * 0.6 + smoothstep(0.62, 0.7, n) * 0.4;
	COLOR = vec4(1.0, 0.0, 0.0, a * strength);
}
