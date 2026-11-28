shader_type spatial;
render_mode cull_disabled;

uniform float glow : hint_range(0.0, 1.0) = 0.0;
uniform vec4 candle : source_color = vec4(1.0, 0.74, 0.42, 1.0);
uniform vec4 dark_glass : source_color = vec4(0.11, 0.13, 0.17, 1.0);

void fragment() {
    ALBEDO = mix(dark_glass.rgb, candle.rgb, glow);
    EMISSION = candle.rgb * (3.2 * glow);
    ROUGHNESS = 0.85;
}
