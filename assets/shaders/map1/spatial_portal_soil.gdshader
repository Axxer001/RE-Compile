shader_type spatial;
#include "res://assets/shaders/map1/portal_stone_motion.gdshaderinc"
uniform float seconds = 0.0;
varying float shade;
void vertex() {
	vec2 centre = vec2((INSTANCE_CUSTOM.r - 0.5) * 6.0, INSTANCE_CUSTOM.g * 8.0);
	float seed = INSTANCE_CUSTOM.a;
	float t = stone_progress(centre, seconds);
	float release = 0.45 + 0.39 * seed;
	float age = max(0.0, (t - release) * 1.38);
	// Continue falling even after the stone stops.
	float delay = centre.y * 0.575 + (centre.x > 0.25 ? 0.22 : 0.0);
	age = max(age, seconds - delay - release * 1.38);
	vec3 offset = stone_offset(centre, min(t, release));
	float floor_y = -INSTANCE_CUSTOM.b * 8.0;
	float drop = max(floor_y + 0.035, offset.y - age * (0.15 + age * 4.9));
	float grounded = step(drop, floor_y + 0.036);
	float life = smoothstep(0.27, release, t) * (1.0 - smoothstep(0.48, 1.42, age));
	float size = life * (0.055 + seed * 0.072);
	vec3 clod = VERTEX * size * vec3(0.73 + grounded * 0.55, mix(1.3 + 3.4 * min(age, 0.24), 0.38, grounded), 0.72);
	VERTEX = clod + vec3(offset.x + sin(seed * 37.0) * age * 0.19, drop, offset.z + age * 0.10);
	shade = seed;
}
void fragment() {
	ALBEDO = mix(vec3(0.065, 0.027, 0.012), vec3(0.24, 0.125, 0.053), shade);
	ROUGHNESS = 1.0;
}
