shader_type spatial;
#include "res://assets/shaders/map1/portal_stone_motion.gdshaderinc"
uniform sampler2D palette : source_color, filter_nearest_mipmap;
uniform float seconds = 0.0;
varying vec3 stone_coord;
varying float soil;
void vertex() {
	vec3 centre = (COLOR.rgb - vec3(0.5, 0.0, 0.5)) * vec3(6.0, 8.0, 4.0);
	float t = stone_progress(centre.xy, seconds);
	float settle = 1.0 - smoothstep(0.0, 1.0, t);
	float angle = settle * sign(centre.x) * 0.30 + stone_shake(t, centre.x * 2.4 + centre.y) * 0.051;
	mat2 twist = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle)));
	vec3 local = VERTEX - centre;
	stone_coord = VERTEX;
	soil = settle;
	local.xy = twist * local.xy;
	NORMAL.xy = twist * NORMAL.xy;
	VERTEX = centre + local * smoothstep(0.0, 0.42, t) + stone_offset(centre.xy, t);
}
void fragment() {
	vec3 cell = floor(stone_coord * vec3(9.0, 3.0, 9.0));
	float grain = fract(sin(dot(cell, vec3(12.989, 44.32, 78.23))) * 4375.2);
	float mud = smoothstep(0.16, 0.42, soil - grain * 0.62);
	ALBEDO = mix(texture(palette, UV).rgb, mix(vec3(0.073, 0.034, 0.016), vec3(0.21, 0.103, 0.043), grain), mud);
	ROUGHNESS = 1.0;
}
