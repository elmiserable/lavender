float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Soft noise. The random values sit in a small picture and the graphics card
// blends between them, which is far cheaper than working them out per pixel.
global uniform sampler2D noise_map : filter_linear, repeat_enable;

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return textureLod(noise_map, (i + f + 0.5) / 128.0, 0.0).r;
}
