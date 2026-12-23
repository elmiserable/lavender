// Shared by everything the sun shines on.
//
// The scene is lit by two parts: a dim, cool light that is everywhere (the
// CanvasModulate colour) and the warm sun on top. Where the shade map says
// something blocks the sun, only the sun's part is left out. Fires and
// attacks still light those spots, so shade fills with firelight.
// See scripts/light/sun_light.gd.

// The shade map: a small picture of what's on screen, one pixel per art
// pixel. Red = shade from trees, houses, clouds... Green = the soft dark spot
// right under things.
global uniform sampler2D shade_map : filter_nearest, repeat_disable;
// Where the shade map lies in the world: x, y, width, height.
global uniform vec4 shade_area;

vec2 shade_here(vec2 world) {
	return textureLod(shade_map, (floor(world) + 0.5 - shade_area.xy) / shade_area.zw, 0.0).rg;
}

// Use inside light(). `sun` is how much sun reaches this pixel (0 to 1).
// (A macro, because light() is the only place that knows about the lights.)
#define SUNLIT(sun) \
	float facing = max(0.0, dot(NORMAL, LIGHT_DIRECTION)); \
	if (LIGHT_IS_DIRECTIONAL) { \
		LIGHT = vec4(COLOR.rgb * LIGHT_COLOR.rgb * facing * sun, LIGHT_COLOR.a); \
	} else { \
		/* Partly grey, so firelight looks warm on green grass, not yellow-green. */ \
		vec3 lit = mix(COLOR.rgb, vec3(dot(COLOR.rgb, vec3(0.35, 0.5, 0.15))), 0.45); \
		LIGHT = vec4(lit * LIGHT_COLOR.rgb * LIGHT_ENERGY * facing, LIGHT_COLOR.a); \
	}

#include "noise.gdshaderinc"
