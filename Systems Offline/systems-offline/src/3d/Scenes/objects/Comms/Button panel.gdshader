shader_type spatial;

uniform vec4 base_color : source_color = vec4(0.2, 0.2, 0.2, 1.0);
uniform vec4 emission_color : source_color = vec4(0.0, 0.8, 1.0, 1.0);

uniform float min_emission = 0.5;
uniform float max_emission = 3.0;
uniform float pulse_duration = 4.0;

instance uniform float phase_offset : hint_range(0.0, 1.0) = 0.0;

void fragment() {
    float pulse = (1.0 - cos(
        (TIME / max(pulse_duration, 0.01) + phase_offset) * TAU
    )) * 0.5;

    ALBEDO = base_color.rgb;
    EMISSION = emission_color.rgb *
        mix(min_emission, max_emission, pulse);
}