shader_type spatial;
render_mode unshaded,blend_add,wireframe;

uniform vec3 color: source_color;

void fragment() {
	ALPHA = 0.25;
	ALBEDO = color;
}
