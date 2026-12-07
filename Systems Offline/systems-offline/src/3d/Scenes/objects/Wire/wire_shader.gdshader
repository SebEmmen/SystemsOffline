shader_type spatial;
render_mode cull_disabled;

uniform vec4 locked_color : source_color = vec4(0.6, 0.0, 0.0, 1.0);
uniform vec4 unlocked_color : source_color = vec4(0.0, 0.8, 0.0, 1.0);

group_uniforms Emission;
uniform float locked_emission : hint_range(0.0, 10.0) = 2.0;
uniform float unlocked_emission : hint_range(0.0, 10.0) = 2.0;

group_uniforms Animation;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float transition_width : hint_range(0.001, 0.2) = 0.02;
uniform bool reverse_direction = false;

void fragment() {
    float position = UV.y;

    if (reverse_direction) {
        position = 1.0 - position;
    }

    float edge = progress * (1.0 + transition_width);

    float blend = 1.0 - smoothstep(
        edge - transition_width,
        edge,
        position
    );

    ALBEDO = mix(
        locked_color.rgb,
        unlocked_color.rgb,
        blend
    );

    EMISSION = mix(
        locked_color.rgb * locked_emission,
        unlocked_color.rgb * unlocked_emission,
        blend
    );
}