// The ground: grass, soil and paths.
// - big soft patches of warmer and cooler green, so the tiles don't show
// - shade from the shade map
// - what the elements did to it: scorched, glowing and wet ground
//   (from the element field, see scripts/physics/element_field.gd)
shader_type canvas_item;
#include "lighting.gdshaderinc"

uniform vec3 warm : source_color = vec3(1.1, 1.07, 0.88);
uniform vec3 cool : source_color = vec3(0.9, 0.97, 1.0);
uniform float scale = 0.018;
uniform bool patches = true;

// Red = burning, green = wet, blue = scorched. One pixel per field cell.
global uniform sampler2D field_map : filter_linear, repeat_disable;
global uniform vec2 field_size;

varying vec2 world;
varying float sun;
varying float shine;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 c = COLOR; // already the texture colour times the node colour
	vec2 p = floor(world);
	if (patches) {
		float n = noise(p * scale) * 0.65 + noise(p * scale * 2.7 + 13.0) * 0.35;
		// Three flat steps instead of a smooth blend keeps the pixel-art look.
		c.rgb *= mix(cool, warm, floor(n * 3.0) / 2.0);
	}
	vec3 field = textureLod(field_map, (p + 0.5) / field_size, 0.0).rgb;
	shine = 0.0;
	if (field.r + field.g + field.b > 0.01) {
		// Ragged, dithered edges instead of the field's square cells.
		float grit = hash(p);
		float lumps = noise(p * 0.35) * 0.5 + grit * 0.35;
		float burnt = step(0.25 + lumps * 0.6, field.b);
		float light_burn = step(0.08 + lumps * 0.5, field.b);
		vec3 ash = mix(vec3(0.13, 0.1, 0.12), vec3(0.26, 0.2, 0.18), step(0.7, grit));
		c.rgb = mix(c.rgb, c.rgb * vec3(0.7, 0.56, 0.45), light_burn);
		c.rgb = mix(c.rgb, ash, burnt * 0.88);
		float soaked = step(0.06 + noise(p * 0.22) * 0.18, field.g);
		float pool = step(0.2 + noise(p * 0.22) * 0.22, field.g);
		c.rgb = mix(c.rgb, c.rgb * vec3(0.6, 0.68, 0.8), soaked);
		c.rgb = mix(c.rgb, vec3(0.2, 0.42, 0.68), pool * 0.72);
		float glint = step(0.96, sin(p.x * 0.4 + p.y * 0.9 + TIME * 1.5) * sin(p.x * 0.13 - p.y * 0.3 - TIME));
		c.rgb = mix(c.rgb, vec3(0.75, 0.93, 0.97), pool * glint * 0.7);
		shine = max(soaked * 0.35, pool);
		// Glowing embers while it burns.
		float ember = step(0.97 - field.r * 0.06, hash(p + floor(TIME * 7.0)));
		float hot = step(0.12 + lumps * 0.4, field.r);
		c.rgb = mix(c.rgb, c.rgb * vec3(0.75, 0.42, 0.25), hot);
		c.rgb = mix(c.rgb, vec3(0.98, 0.42, 0.1), ember * hot);
	}
	vec2 shade = shade_here(world);
	sun = (1.0 - shade.r) * (1.0 - shade.g);
	COLOR = c;
}

void light() {
	SUNLIT(sun)
	if (!LIGHT_IS_DIRECTIONAL && shine > 0.0) {
		LIGHT.rgb += LIGHT_COLOR.rgb * LIGHT_ENERGY * shine * 0.12;
	}
}
