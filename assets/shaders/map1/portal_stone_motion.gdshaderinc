float stone_progress(vec2 centre, float seconds) {
	float delay = centre.y * 0.575 + (centre.x > 0.25 ? 0.22 : 0.0);
	return clamp((seconds - delay) / 1.38, 0.0, 1.0);
}

float stone_shake(float t, float phase) {
	float lift = smoothstep(0.05, 0.22, t) * (1.0 - smoothstep(0.28, 0.56, t));
	float seat = smoothstep(0.64, 0.72, t) * (1.0 - smoothstep(0.72, 1.0, t));
	return lift * sin(t * 26.0 + phase) * 0.75 + seat * sin((t - 0.69) * 41.0);
}

vec3 stone_offset(vec2 centre, float t) {
	float shake = stone_shake(t, centre.x * 2.4 + centre.y);
	return (1.0 - smoothstep(0.0, 1.0, t)) * vec3(sign(centre.x) * 0.78, -1.45, 0.38)
		+ vec3(shake * 0.065, shake * 0.032, 0.0);
}
