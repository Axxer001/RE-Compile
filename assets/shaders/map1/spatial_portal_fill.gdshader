// spatial_portal_fill [RE:Compile, 2026-11-29; docs/plan-map1-hills.md §5]
// Purpose: a node portal's fill: a slow nebula fog inside the pointed arch, additive, fading at every
// edge. No texture: value noise in the shader (4 octaves, no texture reads at all).
// Target: Forward+ and Mobile, desktop; one quad per portal, at most ~4 on screen. Budget: ~40 ALU ops
// per fragment; no branches (step/smoothstep/mix only).
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

group_uniforms look;
uniform float ignition = 1.0;
uniform vec4 tint : source_color = vec4(0.25, 0.85, 1.0, 1.0); // the bright fog
uniform vec4 deep : source_color = vec4(0.05, 0.18, 0.4, 1.0); // the dark fog between its wisps
uniform float strength : hint_range(0.0, 2.0) = 1.0;           // overall brightness (the way back is dimmer)
group_uniforms motion;
uniform float speed : hint_range(0.0, 0.5) = 0.06;             // swirl turns per second (slow)
group_uniforms shape;
uniform float arch_from_top : hint_range(0.1, 0.9) = 0.42;     // the pointed arch takes this share of the quad, from the top
uniform float arch_point : hint_range(1.0, 3.0) = 1.7;         // how sharply its sides close to the apex
uniform float edge_soft : hint_range(0.01, 0.3) = 0.08;        // the soft fade at the arch's sides

const float OCTAVES_GAIN = 0.5;  // fbm: each octave half the last
const float OCTAVES_LACUNARITY = 2.03;
const float SWIRL_TWIST = 3.0;   // radians of twist per unit of radius
const float SWIRL_SPEED = 6.0;   // multiplies `speed` for the swirl's turning

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f); // smooth interpolation weights
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) { v += a * noise(p); p *= OCTAVES_LACUNARITY; a *= OCTAVES_GAIN; }
	return v;
}

void fragment() {
	vec2 uv = UV;
	// The pointed arch: full width below arch_from_top; above it the sides close to a point.
	float t_arch = clamp((arch_from_top - uv.y) / arch_from_top, 0.0, 1.0); // 0 at the springing, 1 at the apex
	float half_w = 0.5 * (1.0 - pow(t_arch, arch_point));
	float side = 1.0 - smoothstep(half_w - edge_soft, half_w, abs(uv.x - 0.5));
	float bottom = smoothstep(1.0, 0.9, uv.y);
	// The nebula: a slow swirl of two fbm layers, brightest at the middle.
	float t = TIME * speed;
	vec2 c = (uv - 0.5) * vec2(1.0, 1.6);
	float swirl = atan(c.y, c.x) + length(c) * SWIRL_TWIST - t * SWIRL_SPEED;
	vec2 q = vec2(cos(swirl), sin(swirl)) * length(c) * 2.4;
	float n = fbm(q * 2.2 + vec2(t, -t * 0.7)) * 0.75 + fbm(uv * 5.0 - vec2(t * 0.5, t)) * 0.45;
	float core = 1.0 - smoothstep(0.0, 0.55, length(c));
	vec3 col = mix(deep.rgb, tint.rgb, clamp(n * 1.2 + core * 0.5, 0.0, 1.0));
	ALBEDO = col * strength * (0.55 + 0.6 * n);
	ALPHA = side * bottom * ignition;
}
