// Makes leaves and grass lean in the wind. The bottom of the sprite stays
// put; the top moves most. Each object sways a little out of step.
shader_type canvas_item;

uniform float amount = 1.0;
uniform float speed = 1.3;
uniform float fade = 1.0;

void vertex() {
	float x = MODEL_MATRIX[3].x * 0.07 + MODEL_MATRIX[3].y * 0.03;
	float top = pow(1.0 - UV.y, 2.0);
	float gust = 0.6 + 0.4 * sin(TIME * 0.37 + x * 0.2);
	VERTEX.x += (sin(TIME * speed + x) + 0.4 * sin(TIME * speed * 2.3 + x * 1.7)) * amount * top * gust;
}

