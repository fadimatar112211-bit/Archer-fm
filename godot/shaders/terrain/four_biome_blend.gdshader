shader_type spatial;
render_mode cull_back;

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
    // Vertex COLOR is a four-channel splat map:
    // R = volcanic ash, G = snow, B = forest grass, A = desert sand.
    vec4 weights = max(COLOR, vec4(0.0));
    weights /= max(dot(weights, vec4(1.0)), 0.0001);

    vec2 p = world_position.xz;
    float broad = value_noise(p * 0.22);
    float medium = value_noise(p * 1.7);
    float fine = value_noise(p * 7.5);
    float grain = value_noise(p * 19.0);

    // FOREST: layered grass color, fine organic flecks and darker patches.
    float grass_fleck = smoothstep(0.68, 0.91, grain);
    float grass_shade = 0.78 + broad * 0.28 + medium * 0.12;
    vec3 grass = vec3(0.055, 0.19, 0.035) * grass_shade;
    grass = mix(grass, vec3(0.16, 0.34, 0.055), grass_fleck * 0.42);

    // DESERT: warm sand with long wind-carved ripple bands.
    float dune_wave = sin(p.x * 0.72 + p.y * 0.34 + medium * 2.1);
    float sand_ripple = smoothstep(-0.45, 0.72, dune_wave);
    vec3 sand = mix(vec3(0.40, 0.235, 0.095), vec3(0.68, 0.45, 0.20), sand_ripple);
    sand *= 0.88 + broad * 0.18 + fine * 0.08;

    // SNOW: cool blue-white packed snow with soft wind-scoured variation.
    float snow_sheen = smoothstep(0.70, 0.96, grain);
    vec3 snow = mix(vec3(0.56, 0.72, 0.82), vec3(0.94, 0.97, 1.0), 0.48 + medium * 0.30);
    snow += vec3(0.035, 0.055, 0.075) * snow_sheen;

    // VOLCANO: charcoal basalt, ash noise and thin branching-looking hot seams.
    float crack_field = abs(sin(p.x * 1.18 + sin(p.y * 0.63) * 1.4) *
                            cos(p.y * 1.05 + medium * 1.3));
    float lava_crack = 1.0 - smoothstep(0.0, 0.055 + fine * 0.025, crack_field);
    vec3 ash = vec3(0.055, 0.042, 0.038) * (0.72 + broad * 0.34 + fine * 0.12);
    ash = mix(ash, vec3(1.0, 0.14, 0.012), lava_crack * 0.78);

    vec3 blended = ash * weights.r + snow * weights.g + grass * weights.b + sand * weights.a;
    ALBEDO = blended;
    ROUGHNESS = 0.94;
    SPECULAR = 0.08;
}