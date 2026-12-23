// Wind for everything that grows. Gusts roll across the world as waves, so a
// whole meadow leans in turn instead of every plant shaking by itself.
global uniform vec2 wind;

float wind_lean(vec2 root, float time) {
	float along = dot(root, normalize(wind + vec2(0.001, 0.0)));
	float gust = sin(along * 0.022 - time * 0.9) * 0.5 + 0.5;
	gust = gust * gust * (0.65 + 0.35 * sin(along * 0.007 - time * 0.31));
	float flutter = sin(time * 3.1 + root.x * 0.31 + root.y * 0.17) * (0.25 + 0.6 * gust);
	return (gust * 1.9 + flutter * 0.7) * length(wind) * sign(wind.x + 0.001);
}
