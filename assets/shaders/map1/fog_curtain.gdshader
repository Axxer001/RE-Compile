shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;

// 0..1 reversed-Z scene depth. Engine-bound, never tween.
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
// 0..1 red-channel noise. Bind clouds_01.tres once, never tween.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
// 0..1 sRGB per channel. Hold at #1a1f1c during transitions.
uniform vec3 fog_color : source_color = vec3(0.10196078, 0.12156863, 0.10980392);
// 0 open to 1 sealed. Tween the full range over 1.2 s in either direction.
uniform float cover : hint_range(0.0, 1.0) = 0.0;
// Legacy 0..1 alias. Same tween as cover. Leave the unused control at zero.
uniform float density : hint_range(0.0, 1.0) = 0.0;
// 0.01..10 m of view-depth separation. Hold at 2.5 m.
uniform float soft_distance : hint_range(0.01, 10.0) = 2.5;
// 0..10 m camera radius where visibility begins. Hold at 0.8 m.
uniform float near_fade_start : hint_range(0.0, 10.0) = 0.8;
// 0.01..20 m camera radius where visibility is full. Hold at 4 m, above start.
uniform float near_fade_end : hint_range(0.01, 20.0) = 4.0;
// Signed UV cycles/s per axis, unbounded. Hold at (0.015, 0.006).
uniform vec2 wind = vec2(0.015, 0.006);

varying vec2 noise_uv;

void vertex() {
	vec3 world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Project along the card's horizontal axis so all pathway headings retain detail.
	vec3 across = normalize(MODEL_MATRIX[0].xyz);
	noise_uv = vec2(dot(world_position, across), world_position.y) * 0.12;
}

void fragment() {
	float depth = textureLod(depth_tex, SCREEN_UV, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	depth = depth * 2.0 - 1.0;
#endif
	vec4 scene = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float gap = VERTEX.z - scene.z / max(scene.w, 0.000001);
	float contact = smoothstep(0.0, soft_distance, gap);
	float proximity = smoothstep(near_fade_start, max(near_fade_end, near_fade_start + 0.001), length(VERTEX));

	vec2 drift = wind * TIME;
	float broad = texture(noise_tex, noise_uv - drift).r;
	float fine = texture(noise_tex, noise_uv * 2.1 - drift * 1.35).r;
	float cloud = mix(broad, fine, 0.3);
	float seal = clamp(max(cover, density), 0.0, 1.0);
	float threshold = (1.0 - cloud) * 0.65;
	float coverage = smoothstep(threshold, threshold + 0.35, seal);

	ALBEDO = fog_color;
	ALPHA = coverage * contact * proximity;
}

/*
Asset Handoff Spec
res://assets/shaders/map1/fog_curtain.gdshader

Uniform          Type        Default                     Range
depth_tex        sampler2D   engine viewport depth       sampled 0..1
noise_tex        sampler2D   unassigned (bind cloud)     sampled red 0..1
fog_color        vec3        #1a1f1c (source_color)      0..1 per channel
cover            float       0                           0..1
density          float       0                           0..1
soft_distance    float       2.5 m                       0.01..10 m
near_fade_start  float       0.8 m                       0..10 m
near_fade_end    float       4.0 m                       0.01..20 m, above start
wind             vec2        (0.015, 0.006) cycles/s     any signed pair

Opus / _curtain(): assign this shader to a separate ShaderMaterial per curtain.
Bind res://assets/BinbunSky/textures/clouds/clouds_01.tres to noise_tex.
Use the upright 13.2 x 10 m QuadMesh with zero subdivisions.
Tween cover linearly 0 -> 1 to seal or 1 -> 0 to open, over 1.2 s.
Legacy callers may drive density instead. The larger value wins, so clear
the unused alias to zero. At full seal the noise mask is opaque. Ground,
wall and camera fades still apply.
*/
