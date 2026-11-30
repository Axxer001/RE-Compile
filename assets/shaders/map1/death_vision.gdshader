shader_type canvas_item;
uniform vec2 book_uv = vec2(0.5);
uniform float lift_light = 0.0;
void fragment() {
	vec2 offset = UV - book_uv;
	offset.x *= SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	float pool = 1.0 - smoothstep(0.055, 0.29, length(offset));
	COLOR.a *= 1.0 - 0.64 * pool * lift_light;
}
