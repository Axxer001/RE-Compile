// spatial_seal_barrier [RE:Compile, 2026-11-30; Sir: a sealed portal's magic barrier, docs/plan-breakthrough-chanting.md]
// Purpose: the dome round a portal sealed for Breakthrough Chanting: chant blue (#3fb6ff), additive, bright at its
// fresnel rim, a faint hex grid drifting slowly up it, and a glowing ring where it meets the ground (its 5 m edge).
// One hemisphere mesh, this one shader; no textures, no lights, no per-frame uniform writes (TIME drives it).
// Target: Forward+ and Mobile, desktop; one or two on screen. Budget: ~35 ALU ops per fragment; no branches.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

group_uniforms look;
uniform vec4 tint : source_color = vec4(0.247, 0.714, 1.0, 1.0); // #3fb6ff
uniform float rim_power : hint_range(0.5, 6.0) = 2.4;           // how tight the fresnel rim is
uniform float rim_strength : hint_range(0.0, 3.0) = 1.3;
uniform float body_strength : hint_range(0.0, 1.0) = 0.07;      // the faint fill across the dome's face
uniform float hex_strength : hint_range(0.0, 1.0) = 0.22;
uniform float ring_strength : hint_range(0.0, 4.0) = 2.2;       // the ground ring at the base
group_uniforms motion;
uniform float local_height = 5.0;
uniform float deployment : hint_range(0.0, 1.0) = 1.0;
uniform float drift : hint_range(0.0, 0.5) = 0.04;              // the hex grid's climb, in cells per second

const float HEX_SCALE = 9.0;      // hex cells across the dome (around and up)
const float HEX_LINE = 0.07;      // a cell edge's width (of the cell)
const float RING_HEIGHT = 0.06;   // the base ring: this share of the dome's height

varying float height01;           // 0 at the ground, 1 at the top

void vertex() {
	height01 = clamp(VERTEX.y / local_height, 0.0, 1.0);
}

// Distance to the nearest hex cell edge (0 on an edge, ~0.5 at a cell's middle).
float hex_edge(vec2 p) {
	const vec2 s = vec2(1.0, 1.7320508);
	vec2 a = mod(p, s) - s * 0.5;
	vec2 b = mod(p - s * 0.5, s) - s * 0.5;
	vec2 g = dot(a, a) < dot(b, b) ? a : b;
	vec2 q = abs(g);
	return 0.5 - max(dot(q, normalize(vec2(1.0, 1.7320508))), q.x);
}

void fragment() {
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float rim = pow(1.0 - facing, rim_power) * rim_strength;
	vec2 hp = vec2(UV.x * HEX_SCALE * 2.0, UV.y * HEX_SCALE + TIME * drift * HEX_SCALE);
	float hex = (1.0 - smoothstep(0.0, HEX_LINE, hex_edge(hp))) * hex_strength;
	float ring = (1.0 - smoothstep(0.0, RING_HEIGHT, height01)) * ring_strength;
	float fade_top = 1.0 - smoothstep(0.85, 1.0, height01) * 0.6; // the crown thins out
	float glow = (body_strength + rim + hex) * fade_top + ring;
	float front = mix(-0.06, 1.06, deployment);
	float reveal = 1.0 - smoothstep(front - 0.015, front + 0.015, height01);
	float lip = 1.0 - smoothstep(0.008, 0.047, abs(height01 - front));
	glow = (glow + lip * 1.9) * reveal;
	ALBEDO = tint.rgb * glow;
	ALPHA = clamp(glow, 0.0, 1.0);
}
