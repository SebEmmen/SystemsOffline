
shader_type spatial;

render_mode specular_schlick_ggx;

group_uniforms Power;

uniform float power : hint_range(0.0, 1.0) = 0.0;

group_uniforms ScreenColors;

uniform vec4 off_color : source_color =
	vec4(0.045, 0.065, 0.075, 1.0);

uniform vec4 screen_color : source_color =
	vec4(0.025, 0.16, 0.18, 1.0);

uniform vec4 glow_color : source_color =
	vec4(0.1, 0.85, 0.9, 1.0);

uniform float glow_strength : hint_range(0.0, 5.0) = 0.65;

group_uniforms Scanlines;

uniform float scanline_count = 100.0;
uniform float scanline_strength : hint_range(0.0, 1.0) = 0.12;

uniform float scan_speed = 0.25;
uniform float scan_band_width = 0.025;
uniform float scan_band_strength = 0.15;

group_uniforms ScreenEffects;

uniform float flicker_strength : hint_range(0.0, 1.0) = 0.015;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.4;


void fragment() {
	vec2 uv = UV;

	float scanlines = sin(
		uv.y * scanline_count * 6.283185
	) * 0.5 + 0.5;

	float scanline_effect = mix(
		1.0,
		scanlines,
		scanline_strength
	);

	float scan_position = fract(TIME * scan_speed);

	float scan_band = 1.0 - smoothstep(
		0.0,
		scan_band_width,
		abs(uv.y - scan_position)
	);

	float flicker = 1.0 -
		flicker_strength *
		(sin(TIME * 37.0) * 0.5 + 0.5);

	float edge_distance = length(
		(uv - vec2(0.5)) * 1.4
	);

	float vignette = 1.0 -
		smoothstep(0.3, 0.95, edge_distance)
		* vignette_strength;

	vec3 powered_color =
		screen_color.rgb *
		scanline_effect *
		vignette *
		flicker;

	vec3 emission_color =
		glow_color.rgb *
		glow_strength *
		power *
		scanline_effect *
		vignette *
		flicker;

	emission_color +=
		glow_color.rgb *
		scan_band *
		scan_band_strength *
		power;

	ALBEDO = mix(
		off_color.rgb,
		powered_color,
		power
	);

	EMISSION = emission_color;

	METALLIC = mix(0.65, 0.1, power);
	ROUGHNESS = mix(0.5, 0.3, power);
}
