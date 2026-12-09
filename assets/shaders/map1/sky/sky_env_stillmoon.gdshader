// Stillmoon Heights twilight night sky: dark midnight-violet dome, fine twinkling stars with a
// faint milky way, sparse wispy purple clouds, horizon mist, and moon.
shader_type sky;

uniform sampler2D cloud_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D star_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 horizon : source_color = vec3(0.075, 0.038, 0.145);
uniform vec3 moon_dir = vec3(0.0, 0.57, -0.82);

uniform float star_density : hint_range(0.0, 3.0) = 1.0;  // 0 = no stars, 2 = twice as many
uniform float star_size : hint_range(0.25, 3.0) = 0.72;   // 0.72 = fine pinpoint stars
uniform float milky_way : hint_range(0.0, 1.0) = 0.6;     // 0 = off

float hash13(vec3 p3) {
	p3 = fract(p3 * 0.1031);
	p3 += dot(p3, p3.zyx + 31.32);
	return fract((p3.x + p3.y) * p3.z);
}

vec3 hash33(vec3 p3) {
	p3 = fract(p3 * vec3(0.1031, 0.1030, 0.0973));
	p3 += dot(p3, p3.yxz + 33.33);
	return fract((p3.xxy + p3.yxx) * p3.zyx);
}

// One tier of stars, spread evenly over the whole sphere (no poles, no seams, always round).
// Space is cut into unit cells; every cell inside a thin shell of radius `scale` may hold one star,
// whose sky position is that cell's random point pushed out onto the unit sphere.
//   scale  - how fine the grid is (more = more, smaller cells)   keep - chance a cell holds a star
//   rad    - star radius in radians                              glow - soft halo strength
vec3 star_tier(vec3 dir, float scale, float keep, float rad, float lum_lo, float lum_hi, float glow, float seed, float time_val) {
	vec3 base = floor(dir * scale);
	vec3 offs = vec3(seed * 17.0, seed * 31.0, seed * 7.0);
	vec3 acc = vec3(0.0);

	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			for (int z = -1; z <= 1; z++) {
				vec3 id = base + vec3(float(x), float(y), float(z));
				vec3 sid = id + offs;
				if (hash13(sid) > keep) {
					continue;
				}
				vec3 pos = id + hash33(sid + 5.17);
				float len_p = length(pos);
				if (abs(len_p - scale) > 0.5) {
					continue; // only the cells in the shell count, so density is the same everywhere
				}

				float b = hash13(sid + 9.1);
				b *= b; // many dim stars, few bright ones
				float r = rad * mix(0.80, 1.18, b);
				float cut = r * 2.6;
				float d = length(dir - pos / len_p);
				if (d > cut) {
					continue;
				}

				float core = exp(-pow(d / r, 2.0) * 2.5);
				float halo = glow * pow(1.0 - d / cut, 3.2);
				float h2 = hash13(sid + 2.2);
				float twinkle = 1.0 - 0.18 * (0.5 + 0.5 * sin(time_val * (0.7 + 1.8 * h2) + h2 * 37.0));

				// Mostly white, some blue-white, a few warm gold
				float h3 = hash13(sid + 7.7);
				vec3 tint = vec3(1.0, 0.97, 0.93);
				tint = mix(tint, vec3(0.70, 0.82, 1.0), clamp(1.0 - h3 / 0.35, 0.0, 1.0));
				tint = mix(tint, vec3(1.0, 0.84, 0.64), clamp((h3 - 0.78) / 0.22, 0.0, 1.0));

				acc += tint * (core + halo) * mix(lum_lo, lum_hi, b) * twinkle;
			}
		}
	}
	return acc;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float up = clamp(dir.y, 0.0, 1.0);

	// 1. Dark midnight-violet sky dome; exact `horizon` color at and below eye level
	vec3 zenith_col = vec3(0.018, 0.006, 0.048);
	vec3 mid_violet = vec3(0.055, 0.020, 0.135);
	vec3 low_glow   = mix(horizon, vec3(0.14, 0.065, 0.26), 0.45);

	vec3 sky_col = mix(horizon, low_glow, smoothstep(0.0, 0.08, dir.y));
	sky_col = mix(sky_col, mid_violet, smoothstep(0.07, 0.30, dir.y));
	sky_col = mix(sky_col, zenith_col, smoothstep(0.26, 0.85, dir.y));

	// 2. Full moon disc + lunar shading + soft corona
	vec3 m_dir = normalize(moon_dir);
	float moon_dot = max(dot(dir, m_dir), 0.0);
	float moon_ang = acos(clamp(dot(dir, m_dir), -1.0, 1.0));

	vec3 moon_right = normalize(cross(vec3(0.0, 1.0, 0.0), m_dir));
	vec3 moon_up = cross(m_dir, moon_right);
	vec2 moon_uv = vec2(dot(dir, moon_right), dot(dir, moon_up)) * 14.0 + 0.5;
	float maria = texture(cloud_tex, moon_uv * 0.42).r;

	float moon_radius = 0.042;
	float moon_disc = 1.0 - smoothstep(moon_radius - 0.001, moon_radius + 0.003, moon_ang);
	vec3 moon_surface = mix(vec3(0.84, 0.82, 0.96), vec3(1.0, 0.99, 1.0), smoothstep(0.28, 0.72, maria));

	float inner_halo = pow(moon_dot, 85.0) * 0.48;
	float outer_halo = pow(moon_dot, 12.0) * 0.16;
	vec3 halo_col = vec3(0.55, 0.40, 0.85) * (inner_halo + outer_halo);

	// 3. Sparse, wispy dark-violet clouds (high threshold keeps most of the sky open)
	float cloud_alpha = 0.0;
	if (dir.y > 0.01) {
		vec2 cloud_uv = dir.xz / (dir.y + 0.25);
		float c_base = texture(cloud_tex, cloud_uv * 0.18 + vec2(TIME * 0.003, TIME * 0.0012)).r;
		float c_mid = texture(cloud_tex, cloud_uv * 0.42 - vec2(TIME * 0.002, -TIME * 0.0022)).r;

		float raw_cloud = c_base * 0.65 + c_mid * 0.35;
		cloud_alpha = smoothstep(0.64, 0.90, raw_cloud);
		cloud_alpha *= smoothstep(0.01, 0.16, up) * (1.0 - smoothstep(0.72, 0.98, up));

		vec3 cloud_dark = vec3(0.032, 0.010, 0.088);
		vec3 cloud_bright = mix(vec3(0.16, 0.08, 0.30), vec3(0.38, 0.24, 0.60), pow(moon_dot, 3.0) * 0.8 + 0.1);
		float edge_light = smoothstep(0.58, 0.90, c_mid * 0.6 + c_base * 0.4);
		vec3 cloud_col = mix(cloud_dark, cloud_bright, edge_light);

		sky_col = mix(sky_col, cloud_col, cloud_alpha * 0.42);
	}

	// 4. Milky way: a faint dusty violet band across the sky
	vec3 gal_n = normalize(vec3(0.55, 0.35, 0.76));
	vec3 gal_t = normalize(cross(gal_n, vec3(0.0, 1.0, 0.0)));
	vec3 gal_b = cross(gal_n, gal_t);
	float band = exp(-pow(dot(dir, gal_n), 2.0) / 0.018);
	vec2 gal_uv = vec2(dot(dir, gal_t), dot(dir, gal_b));
	float dust = texture(cloud_tex, gal_uv * 1.3 + 0.5).r * 0.6 + texture(cloud_tex, gal_uv * 3.1 + 0.2).r * 0.4;
	float mw = band * smoothstep(0.30, 0.80, dust) * milky_way;
	sky_col += vec3(0.16, 0.11, 0.30) * mw * 0.45 * smoothstep(0.0, 0.20, dir.y);

	// 5. Stars: three finer tiers (a few bright pinpoints, medium stars, and fine dust), denser inside the milky way
	vec3 star_col = vec3(0.0);
	if (dir.y > 0.0) {
		float dens = star_density;
		float sz = star_size;
		star_col += star_tier(dir, 14.0, 0.10 * dens,                  0.0045 * sz, 1.3, 2.3, 0.12, 0.0, TIME);
		star_col += star_tier(dir, 30.0, 0.12 * dens,                  0.0032 * sz, 0.75, 1.5, 0.05, 1.0, TIME);
		star_col += star_tier(dir, 56.0, 0.07 * dens * (1.0 + 1.5 * mw), 0.0024 * sz, 0.50, 1.05, 0.00, 2.0, TIME);

		float horizon_fade = smoothstep(0.02, 0.16, dir.y);
		float extinction = 0.35 + 0.65 * smoothstep(0.04, 0.45, dir.y); // low stars are dimmer, like real thick air
		float moon_clear = smoothstep(0.06, 0.20, moon_ang);            // keep the moon's glow clean
		star_col *= horizon_fade * extinction * moon_clear * (1.0 - cloud_alpha * 0.6);
	}

	COLOR = sky_col + star_col + halo_col;
	COLOR = mix(COLOR, moon_surface * 1.4, moon_disc);
}