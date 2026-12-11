shader_type canvas_item;

uniform float pulse_speed = 2.5;
uniform float pulse_strength = 0.045;
uniform float minimum_brightness = 0.65;

uniform vec2 eye_center = vec2(0.49, 0.43);
uniform vec2 eye_radius = vec2(0.30, 0.34);

void fragment() {
	vec2 uv = UV;

	float pulse = sin(TIME * pulse_speed) * 0.5 + 0.5;

	float distance_to_eye = length(
		(uv - eye_center) / eye_radius
	);

	float eye_mask = 1.0 - smoothstep(
		0.75, 1.0, distance_to_eye
	);

	float scale = 1.0 + pulse * pulse_strength;

	vec2 scaled_uv = eye_center +
		(uv - eye_center) / scale;

	uv = mix(uv, scaled_uv, eye_mask);

	vec4 logo = texture(TEXTURE, uv);

	float brightness = mix(
		minimum_brightness,
		1.0,
		pulse
	);

	// Convert the black logo to white.
	logo.rgb = vec3(1.0) - logo.rgb;

	// Only pulse the eye.
	logo.rgb *= mix(1.0, brightness, eye_mask);

	COLOR = logo;
}