shader_type spatial;
render_mode unshaded;

uniform sampler2D poster_texture : source_color;
uniform float rotation_degrees : hint_range(-180.0, 180.0) = 90.0;
uniform vec2 texture_scale = vec2(1.0, 1.0);
uniform vec2 texture_offset = vec2(0.0, 0.0);

void fragment() {
    float angle = radians(rotation_degrees);

    vec2 uv = UV - vec2(0.5);

    mat2 rotation = mat2(
        vec2(cos(angle), -sin(angle)),
        vec2(sin(angle), cos(angle))
    );

    uv = rotation * uv;
    uv = uv * texture_scale;
    uv += vec2(0.5) + texture_offset;

    vec4 tex = texture(poster_texture, uv);

    ALBEDO = tex.rgb;
}
