shader_type spatial;

render_mode unshaded, blend_add, depth_draw_never, cull_back;

uniform vec4 glow_color : source_color = vec4(0.25, 0.85, 1.0, 1.0);
uniform float glow_strength : hint_range(0.0, 3.0) = 0.8;
uniform float fresnel_power : hint_range(0.5, 8.0) = 3.0;

uniform float pulse_speed : hint_range(0.0, 5.0) = 1.5;
uniform float pulse_amount : hint_range(0.0, 1.0) = 0.2;

uniform bool glow_enabled = true;

void fragment() {
	float fresnel = pow(
		1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0),
		fresnel_power
	);

	float pulse = 1.0 + sin(TIME * pulse_speed) * pulse_amount;

	float intensity = fresnel * glow_strength * pulse;

	ALBEDO = glow_color.rgb * intensity;
	ALPHA = glow_enabled ? 1.0 : 0.0;
}