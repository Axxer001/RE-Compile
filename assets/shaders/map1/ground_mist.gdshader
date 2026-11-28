shader_type fog;

uniform float density : hint_range(0.0, 0.08) = 0.025;
uniform float band_height : hint_range(0.0, 4.0) = 1.5;
uniform float fade_height : hint_range(0.0, 8.0) = 3.0;
uniform float edge_fade : hint_range(0.1, 12.0) = 3.0;
uniform float drift_speed : hint_range(0.0, 1.0) = 0.2;
uniform vec4 tint : source_color = vec4(0.101961, 0.121569, 0.109804, 1.0);

void fog() {
    float height = UVW.y * SIZE.y;
    float band = 1.0 - smoothstep(band_height, max(fade_height, band_height + 0.001), height);
    vec2 wall_distance = min(UVW.xz, vec2(1.0) - UVW.xz) * SIZE.xz;
    float edge = smoothstep(0.0, edge_fade, min(wall_distance.x, wall_distance.y));
    vec2 field = WORLD_POSITION.xz - vec2(TIME * drift_speed, 0.0);
    float ripple = sin(dot(field, vec2(0.87, 0.42)) + 0.9 * sin(field.y * 0.72));
    DENSITY = density * band * edge * (0.8 + 0.2 * ripple);
    ALBEDO = tint.rgb;
}
