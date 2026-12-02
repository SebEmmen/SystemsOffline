shader_type spatial;
render_mode unshaded, blend_add, cull_disabled,
	depth_draw_never, shadows_disabled;

uniform vec4 spark_color : source_color = vec4(
	1.0, 0.45, 0.08, 1.0
);

uniform float intensity : hint_range(0.0, 20.0) = 5.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		INV_VIEW_MATRIX[0],
		INV_VIEW_MATRIX[1],
		INV_VIEW_MATRIX[2],
		MODEL_MATRIX[3]
	);
}

void fragment() {
	vec2 uv = UV * 2.0 - 1.0;

	float shape = max(
		1.0 - length(uv), 0.0
	);

	float core = pow(shape, 3.0);

	ALBEDO = spark_color.rgb * intensity
		+ vec3(core * intensity);

	ALPHA = shape;
}