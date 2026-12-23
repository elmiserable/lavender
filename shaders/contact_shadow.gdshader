// The soft dark spot right under a thing, drawn into the shade map.
shader_type canvas_item;
render_mode unshaded, blend_add;

void fragment() {
	COLOR = vec4(0.0, 1.0, 0.0, texture(TEXTURE, UV).a * COLOR.a);
}
