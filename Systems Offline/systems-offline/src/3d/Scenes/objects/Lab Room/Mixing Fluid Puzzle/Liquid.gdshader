shader_type spatial;

uniform vec4 liquid_color : source_color = vec4(0.1, 0.8, 0.35, 1.0);

uniform float wave_strength : hint_range(0.0, 0.05) = 0.003;
uniform float wave_speed = 2.0;
uniform float wave_frequency = 25.0;
uniform float glow_strength : hint_range(0.0, 3.0) = 0.3;

uniform float mesh_height = 0.2;

varying vec3 local_position;

void vertex() {
    float wave = sin(
        VERTEX.x * wave_frequency + TIME * wave_speed
    ) * cos(
        VERTEX.z * wave_frequency + TIME * wave_speed
    );

    float top_weight = smoothstep(
        -mesh_height * 0.5,
        mesh_height * 0.5,
        VERTEX.y
    );

    VERTEX.y += wave * wave_strength * top_weight;

    local_position = VERTEX;
}

void fragment() {
    float height = clamp(
        local_position.y / mesh_height + 0.5,
        0.0, 1.0
    );

    ALBEDO = mix(
        liquid_color.rgb * 0.45,
        liquid_color.rgb,
        height
    );

    ROUGHNESS = 0.15;
    METALLIC = 0.0;
    SPECULAR = 0.8;

    EMISSION = liquid_color.rgb * glow_strength;
}