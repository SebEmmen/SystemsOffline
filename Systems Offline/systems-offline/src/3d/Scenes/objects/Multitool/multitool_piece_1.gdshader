shader_type spatial;

render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;

uniform vec4 glow_color : source_color = vec4(1.0, 0.0, 0.0, 1.0);
uniform float glow_strength : hint_range(0.0, 55550.0) = 10.0;

void fragment() {
    ALBEDO = glow_color.rgb * glow_strength;
    ALPHA = 1.0;
}