// sky_env_stillmoon [RE:Compile, 2026-11-30; Sir: "a sky and a moon" for Stillmoon Heights]
// Purpose: the night sky over Map 1: a dark gradient that melts into the fog colour at the horizon, one
// slow cloud layer, sparse stars and a visible moon (with a soft halo) where the Moon light shines from.
// Adapted from "Godot Skies" by Binbun (assets/BinbunSky/shader/main.gdshader, CC0 1.0; ledgered
// 2026-11-13): night only (no day, sunset or sun), one cloud layer sampled once (the original took two
// layers twice) and one star sample: two texture reads per pixel.
// Target: Forward+ and Mobile, desktop. Drawn only where no geometry is (the background); the
// environment's ambient and reflections do not read it.
shader_type sky;

group_uniforms Sky;
uniform vec4 zenith : source_color = vec4(0.035, 0.045, 0.06, 1.0);   // overhead
uniform vec4 horizon : source_color = vec4(0.102, 0.122, 0.110, 1.0); // = art_direction.FOG: the horizon is the fog
uniform float horizon_exponent : hint_range(0.5, 8.0) = 3.0;           // how quickly the fog colour gives way to the sky

group_uniforms Clouds;
uniform sampler2D cloud_tex : repeat_enable;                          // BinbunSky's clouds_01 noise
uniform vec4 cloud_color : source_color = vec4(0.16, 0.18, 0.2, 1.0);  // moonlit cloud, close to the fog
uniform float cloud_density : hint_range(0.0, 1.0) = 0.55;
uniform float cloud_tiling = 0.18;
uniform vec2 wind_speed = vec2(0.03, 0.015);                           // slow drift (uv per second)

group_uniforms Stars;
uniform sampler2D star_tex : repeat_enable;                           // BinbunSky's clouds_07 noise
uniform float star_amount : hint_range(0.0, 1.0) = 0.35;

group_uniforms Moon;
uniform vec3 moon_dir = vec3(0.3, 0.6, 0.7);                           // toward the moon (main sets it from the Moon light)
uniform float moon_size : hint_range(0.0003, 0.02) = 0.0015;          // the disc, as 1 - cos(angular radius): ~3° across
uniform float moon_strength : hint_range(0.0, 8.0) = 2.4;
uniform vec4 moon_color : source_color = vec4(0.86, 0.9, 1.0, 1.0);
uniform float halo_strength : hint_range(0.0, 1.0) = 0.18;

const float CLOUD_PLANE = 1.0;     // the clouds lie on a plane this far up (unit sky): flat perspective
const float STAR_CUT = 0.92;       // star noise above this is a star
const float HORIZON_FADE = 0.12;   // clouds and stars fade out below this elevation (the fog band)

void sky() {
	vec3 d = normalize(EYEDIR);
	float up = clamp(d.y, 0.0, 1.0);
	// The gradient: the fog's own colour at the horizon, dark night overhead.
	vec3 col = mix(horizon.rgb, zenith.rgb, 1.0 - pow(1.0 - up, horizon_exponent));
	float above = smoothstep(0.0, HORIZON_FADE, d.y);
	// One cloud layer on a plane overhead (perspective by ray-plane distance), drifting with the wind.
	vec2 cuv = d.xz / max(d.y, 0.05) * CLOUD_PLANE * cloud_tiling + wind_speed * TIME;
	float n = texture(cloud_tex, cuv).r;
	float cloud = smoothstep(1.0 - cloud_density, 1.0, n) * above;
	// Sparse stars between the clouds.
	float s = texture(star_tex, d.xz / max(d.y + 0.35, 0.1) * 1.7).r;
	float star = smoothstep(STAR_CUT, 1.0, s) * star_amount * above * (1.0 - cloud);
	col += vec3(star);
	// The moon: a hard disc and a soft halo, dimmed behind cloud.
	float m = dot(d, normalize(moon_dir));
	float disc = smoothstep(1.0 - moon_size, 1.0 - moon_size * 0.6, m);
	float halo = pow(clamp(m, 0.0, 1.0), 64.0) * halo_strength;
	col += moon_color.rgb * (disc * moon_strength + halo) * (1.0 - cloud * 0.7);
	// Clouds over everything but the moon's glow.
	col = mix(col, cloud_color.rgb + moon_color.rgb * halo * 0.6, cloud * 0.85);
	COLOR = col;
}
