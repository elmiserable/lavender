// Water. Only the blue pixels move and shine; the banks stay as drawn.
// - slow swell and sparkles that catch the sun
// - rings where something touched the water (scripts/light/water_fx.gd)
// - firelight and spells glitter on it
shader_type canvas_item;
#include "lighting.gdshaderinc"

uniform vec3 glint : source_color = vec3(0.78, 0.94, 0.95);
uniform vec3 trough : source_color = vec3(0.8, 0.86, 1.0);
uniform vec3 crest : source_color = vec3(0.36, 0.64, 0.82);

const int MAX_RINGS = 12;
// x, y = where, z = age in seconds, w = strength
uniform vec4 rings[12];
uniform int ring_count = 0;

varying vec2 world;
varying float sun;
varying float is_water;
varying float swell;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 c = COLOR; // already the texture colour times the node colour
	is_water = step(0.12, c.b - c.r) * step(c.r, 0.3);
	vec2 shade = shade_here(world);
	sun = 1.0 - shade.r;
	swell = 0.0;
	if (is_water > 0.5) {
		vec2 p = floor(world);
		float a = sin(p.x * 0.31 + p.y * 0.83 + TIME * 1.7);
		float b = sin(p.x * 0.11 - p.y * 0.23 - TIME * 0.8);
		float wave = a * b;
		float ring = 0.0;
		for (int i = 0; i < ring_count; i++) {
			vec2 d = (p - rings[i].xy) * vec2(1.0, 1.7); // flattened, seen at an angle
			float gap = length(d) - rings[i].z * 26.0;
			float fade = rings[i].w * max(0.0, 1.0 - rings[i].z * 0.8);
			ring += (step(abs(gap), 1.0) + 0.6 * step(abs(gap + 6.0), 0.8) * step(0.25, rings[i].z)) * fade;
		}
		swell = wave;
		c.rgb = mix(c.rgb, c.rgb * trough, step(wave, -0.55));
		// Long, thin lines of brighter water drifting along.
		float line = noise(vec2(p.x * 0.05 + TIME * 0.12, p.y * 0.55 - TIME * 0.3));
		c.rgb = mix(c.rgb, crest, step(0.8, line) * 0.35);
		float spark = step(0.93, wave) * step(0.5, fract(p.x * 0.5)) * step(0.5, fract(p.y * 0.25 + p.x * 0.125));
		c.rgb = mix(c.rgb, glint, spark * 0.8 * (0.25 + 0.75 * sun));
		c.rgb = mix(c.rgb, glint, clamp(ring, 0.0, 0.75));
	}
	COLOR = c;
}

void light() {
	SUNLIT(sun)
	if (!LIGHT_IS_DIRECTIONAL && is_water > 0.5) {
		LIGHT.rgb += LIGHT_COLOR.rgb * LIGHT_ENERGY * (0.1 + 0.6 * step(0.45, swell));
	}
}
