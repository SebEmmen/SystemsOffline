shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back;

uniform vec4 glow_color : source_color = vec4(0.0, 0.8, 1.0, 1.0);
uniform float glow_strength = 2.0;
uniform float edge_power : hint_range(0.5, 10.0) = 3.0;

void fragment() {
    float fresnel = pow(
        1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0),
        edge_power
    );

    ALBEDO = glow_color.rgb * glow_strength;
    ALPHA = fresnel * glow_color.a;
}