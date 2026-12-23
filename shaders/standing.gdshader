// Anything that stands up and is lit by the sun: people, trees, crates.
// It goes dark as one piece when the ground at its feet is in shade.
shader_type canvas_item;
#include "lighting.gdshaderinc"
#include "wind.gdshaderinc"

// How far the top sways in the wind (0 = stiff).
uniform float sway = 0.0;
// A shove from a hit or a gust, in pixels at the top.
uniform float shove = 0.0;
// 1 = dripping wet.
uniform float wet = 0.0;

varying vec2 world;
varying flat vec2 feet;
varying float sun;

void vertex() {
	feet = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy;
	float top = pow(clamp(-VERTEX.y / 60.0, 0.0, 1.0), 1.4);
	VERTEX.x += (wind_lean(feet, TIME) * sway * 1.6 + shove) * top;
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	// Look a little toward the sun, so it isn't darkened by its own shadow.
	vec2 at = feet + vec2(clamp(world.x - feet.x, -5.0, 5.0) - 3.0, -4.0);
	sun = 1.0 - shade_here(at).r;
	vec3 soaked = COLOR.rgb * vec3(0.62, 0.72, 0.9);
	COLOR.rgb = mix(COLOR.rgb, soaked, wet);
}

void light() {
	SUNLIT(sun)
}
