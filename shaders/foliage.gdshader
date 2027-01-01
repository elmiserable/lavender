// Grass and flowers. They lean in the wind, part around whoever walks
// through, and get flattened by gusts and blasts. Burnt ones shrink away.
shader_type canvas_item;
#include "lighting.gdshaderinc"
#include "wind.gdshaderinc"

// Per-plant values travel in the sprite's own colour, because per-sprite
// shader values run out after a few hundred plants:
// red = how much it sways, green = 1 full grown, 0 burnt to the ground.
varying flat float grown;

const int MAX_PUSHERS = 16;
// x, y = where, z = how far it reaches, w = how hard it pushes
uniform vec4 pushers[16];
uniform int pusher_count = 0;

varying vec2 world;
varying flat vec2 root;
varying float sun;

void vertex() {
	float sway = COLOR.r;
	grown = COLOR.g;
	COLOR = vec4(1.0);
	root = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xy;
	float h = max(0.0, -VERTEX.y);
	float bend = h / 14.0;
	vec2 lean = vec2(wind_lean(root, TIME) * sway, 0.0);
	for (int i = 0; i < pusher_count; i++) {
		vec2 away = root - pushers[i].xy;
		float near = clamp(1.0 - length(away) / pushers[i].z, 0.0, 1.0);
		away = away / max(length(away), 0.5);
		lean += vec2(away.x * 8.0 + sign(away.x + 0.01) * 1.5, abs(away.y) * 2.5 + 2.5) * near * pushers[i].w;
	}
	lean.x = clamp(lean.x, -13.0, 13.0);
	lean.y = clamp(lean.y, 0.0, h * 0.7);
	VERTEX += lean * bend * bend;
	VERTEX.y = mix(0.0, VERTEX.y, grown);
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	// Each blade by itself, so a shadow slides across the grass. Darkening a
	// whole clump at once makes the meadow blink when someone walks by.
	sun = 1.0 - (shade_here(vec2(world.x, root.y - 6.0)).r + shade_here(vec2(world.x, root.y - 2.0)).r
		+ shade_here(vec2(world.x, root.y + 2.0)).r) / 3.0;
	COLOR.rgb = mix(vec3(0.16, 0.12, 0.13), COLOR.rgb, smoothstep(0.3, 1.0, grown));
}

void light() {
	SUNLIT(sun)
}
