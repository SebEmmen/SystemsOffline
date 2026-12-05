shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec4 text_color : source_color = vec4(1.0);
uniform float radius = 0.15;
uniform float surface_offset = 0.002;
uniform float taper = 0.0;

void vertex() {
    float angle = VERTEX.x / max(radius, 0.001);

    float r = radius
        + surface_offset
        + VERTEX.y * taper
        + VERTEX.z;

    VERTEX.x = sin(angle) * r;
    VERTEX.z = cos(angle) * r;
}

void fragment() {
    ALBEDO = text_color.rgb;
}