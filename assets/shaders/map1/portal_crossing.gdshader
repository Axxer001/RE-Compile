shader_type canvas_item;
uniform float seconds;
varying vec4 tint;
void vertex(){ tint = COLOR; }
void fragment(){
	vec2 p = UV - vec2(0.5);
	p.x *= SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	float radius = length(p);
	float cover = tint.a;
	float edge = clamp(radius * 1.22, 0.0, 1.0);
	float veil = smoothstep(0.0, 1.0, cover + (edge - 0.40) * 1.8 * cover * (1.0 - cover));
	float angle = atan(p.y,p.x) + 3.14159;
	float ray = floor(angle * 5.0);
	float seed = fract(sin(ray * 67.31) * 129.47);
	float phase = seconds < 0.95 ? -seconds : seconds - 1.90;
	float centre = fract(seed + phase * 1.18) * 1.12;
	float spark = (1.0-smoothstep(0.002,0.055,abs(radius-centre))) * (1.0-smoothstep(0.02,0.12,abs(fract(angle*5.0)-0.5)));
	spark *= smoothstep(0.02,0.27,seconds)*(1.0-smoothstep(1.30,1.70,seconds))*0.60;
	COLOR=vec4(mix(tint.rgb,vec3(1.0),spark),max(veil,spark));
}
