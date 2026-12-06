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
	float broad = value_noise(p * 0.18);
	float medium = value_noise(p * 1.35);
	float fine = value_noise(p * 6.5);
	float grain = value_noise(p * 18.0);

	// Use the terrain mesh's authored four-channel splat map so the rendered
	// biome seams match the sculpted terrain data exactly.
	vec4 weights = max(COLOR, vec4(0.0));
	weights /= max(dot(weights, vec4(1.0)), 0.0001);

	float grass_fleck = smoothstep(0.64, 0.92, grain);
	float grass_shade = 0.72 + broad * 0.24 + medium * 0.14;
	vec3 grass = vec3(0.045, 0.145, 0.028) * grass_shade;
	grass = mix(grass, vec3(0.16, 0.31, 0.055), grass_fleck * 0.48);
	grass = mix(grass, vec3(0.23, 0.30, 0.12), smoothstep(0.72, 0.88, fine) * 0.13);

	float dune_wave = sin(p.x * 0.58 + p.y * 0.31 + medium * 1.8);
	float sand_ripple = smoothstep(-0.5, 0.72, dune_wave);
	vec3 sand = mix(vec3(0.31, 0.19, 0.09), vec3(0.58, 0.39, 0.20), sand_ripple);
	sand *= 0.88 + broad * 0.14 + fine * 0.05;
	float sand_grit = smoothstep(0.68, 0.92, grain);
	sand = mix(sand, vec3(0.28, 0.22, 0.15), sand_grit * 0.10);

	float snow_sheen = smoothstep(0.72, 0.96, grain);
	vec3 snow = mix(vec3(0.43, 0.56, 0.65), vec3(0.73, 0.83, 0.89), 0.38 + medium * 0.30);
	snow += vec3(0.035, 0.05, 0.065) * snow_sheen;

	vec2 ash_warp = p + vec2((broad - 0.5) * 2.8, (medium - 0.5) * 2.4);
	float crack_field = abs(sin(ash_warp.x * 1.18 + sin(ash_warp.y * 0.63) * 1.4) * cos(ash_warp.y * 1.05 + medium * 1.3));
	float lava_crack = 1.0 - smoothstep(0.0, 0.045 + fine * 0.02, crack_field);
	vec3 ash = vec3(0.055, 0.043, 0.04) * (0.72 + broad * 0.34 + fine * 0.12);
	ash = mix(ash, vec3(0.95, 0.12, 0.012), lava_crack * 0.68);

	vec3 base = grass * weights.b + sand * weights.a + snow * weights.g + ash * weights.r;
	ALBEDO = base;
	ROUGHNESS = 0.96;
	SPECULAR = 0.06;
}