shader_type spatial;
render_mode cull_disabled;

varying vec3 world_position;

float hash_noise(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash_noise(i);
	float b = hash_noise(i + vec2(1.0, 0.0));
	float c = hash_noise(i + vec2(0.0, 1.0));
	float d = hash_noise(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_position.xz;
	float broad = value_noise(p * 0.12);
	float medium = value_noise(p * 0.72);
	float fine = value_noise(p * 4.2);
	float grain = value_noise(p * 15.0);

	// Four-channel terrain splat weights are authored by ranger_arena.gd.
	vec4 weights = max(COLOR, vec4(0.0));
	weights /= max(dot(weights, vec4(1.0)), 0.0001);

	// FOREST: fertile earth with readable moss and leaf litter, kept bright enough
	// to retain detail beneath the mobile renderer's soft shadows.
	float moss_patches = smoothstep(0.46, 0.76, value_noise(p * 0.34 + vec2(8.1, 3.7)));
	float leaf_litter = smoothstep(0.70, 0.93, grain);
	float forest_var = 0.76 + broad * 0.28 + medium * 0.16;
	vec3 forest_soil = vec3(0.055, 0.135, 0.040) * forest_var;
	forest_soil = mix(forest_soil, vec3(0.12, 0.22, 0.065), moss_patches * 0.46);
	forest_soil = mix(forest_soil, vec3(0.22, 0.17, 0.09), leaf_litter * 0.20);
	float forest_grain = smoothstep(0.58, 0.88, fine);
	forest_soil *= 0.91 + forest_grain * 0.13;

	// DESERT: muted ochre sand with wind-carved, irregular dune striations.
	float dune_phase = p.x * 0.39 + p.y * 0.22 + (medium - 0.5) * 2.8;
	float dune_ridges = sin(dune_phase + sin(p.y * 0.17 + broad * 2.0) * 1.25);
	float dune_bands = smoothstep(-0.42, 0.72, dune_ridges);
	float wind_ripple = smoothstep(0.60, 0.88, value_noise(p * vec2(2.4, 8.5)));
	vec3 sand = mix(vec3(0.25, 0.155, 0.075), vec3(0.43, 0.285, 0.145), dune_bands);
	sand *= 0.82 + broad * 0.22 + fine * 0.07;
	sand = mix(sand, vec3(0.34, 0.245, 0.145), wind_ripple * 0.20);
	sand = mix(sand, vec3(0.19, 0.145, 0.095), smoothstep(0.78, 0.96, grain) * 0.09);

	// SNOW: cool blue shadowing, wind-packed drifts and fine icy sparkle.
	float snow_drift_noise = value_noise(p * vec2(0.22, 0.48) + vec2(4.0, 11.0));
	float snow_drift = smoothstep(0.34, 0.76, snow_drift_noise);
	float snow_wind = smoothstep(0.60, 0.88, value_noise(p * vec2(1.1, 5.2)));
	float snow_sparkle = smoothstep(0.82, 0.97, grain);
	vec3 snow = mix(vec3(0.245, 0.34, 0.42), vec3(0.49, 0.62, 0.70), snow_drift);
	snow = mix(snow, vec3(0.61, 0.70, 0.73), snow_wind * 0.14);
	snow += vec3(0.045, 0.055, 0.06) * snow_sparkle;

	// VOLCANO: layered charcoal basalt with sparse, branching molten seams.
	vec2 ash_warp = p + vec2((broad - 0.5) * 3.2, (medium - 0.5) * 2.7);
	float crack_field = abs(sin(ash_warp.x * 0.92 + sin(ash_warp.y * 0.48) * 1.25) * cos(ash_warp.y * 0.82 + medium * 1.1));
	float lava_crack = 1.0 - smoothstep(0.0, 0.010 + fine * 0.005, crack_field);
	float basalt_grain = value_noise(p * 3.1);
	vec3 ash = vec3(0.055, 0.046, 0.042) * (0.72 + broad * 0.34 + basalt_grain * 0.16);
	ash = mix(ash, vec3(0.19, 0.055, 0.025), smoothstep(0.72, 0.91, fine) * 0.13);
	ash = mix(ash, vec3(0.62, 0.085, 0.009), lava_crack * 0.38);

	vec3 base = forest_soil * weights.b + sand * weights.a + snow * weights.g + ash * weights.r;

	// Two continuous, gently wandering lanes connect each side of the river.
	// Their surface tint follows the active biome instead of using loose grey pavers.
	float lane_wander = sin(p.y * 0.29) * 0.24 + (value_noise(vec2(1.8, p.y * 0.18)) - 0.5) * 0.65;
	float lane_width = 2.0 + value_noise(vec2(4.2, p.y * 0.34)) * 0.35;
	float lane_core = 1.0 - smoothstep(lane_width, lane_width + 0.55, abs(p.x - lane_wander));
	float northern_lane = smoothstep(-17.2, -15.8, p.y) * (1.0 - smoothstep(-5.8, -4.2, p.y));
	float southern_lane = smoothstep(0.7, 2.0, p.y) * (1.0 - smoothstep(11.0, 12.4, p.y));
	float lane_mask = lane_core * max(northern_lane, southern_lane);
	vec3 lane_palette = weights.r * vec3(0.10, 0.095, 0.09)
		+ weights.g * vec3(0.22, 0.30, 0.35)
		+ weights.b * vec3(0.14, 0.19, 0.12)
		+ weights.a * vec3(0.31, 0.22, 0.13);
	float lane_grain = 0.88 + medium * 0.10 + fine * 0.07;
	vec3 worn_lane = lane_palette * lane_grain;
	base = mix(base, worn_lane, lane_mask * 0.68);

	ALBEDO = base;
	ROUGHNESS = 0.94;
	SPECULAR = 0.045;
}
