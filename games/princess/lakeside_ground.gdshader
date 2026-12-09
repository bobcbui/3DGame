shader_type spatial;
render_mode world_vertex_coords;

varying vec2 location;
varying float altitude;
varying vec3 terrain_normal;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;

float hash_cell(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.345);
	return fract(p.x * p.y);
}

float field_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash_cell(cell);
	float b = hash_cell(cell + vec2(1.0, 0.0));
	float c = hash_cell(cell + vec2(0.0, 1.0));
	float d = hash_cell(cell + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	location = VERTEX.xz;
	altitude = VERTEX.y;
	terrain_normal = normalize(NORMAL);
}

void fragment() {
	float broad = field_noise(location * 0.026);
	float patch = field_noise(location * 0.091 + vec2(17.0, 31.0));
	float clover_patch = field_noise(location * 0.22 + vec2(43.0, 13.0));
	vec3 painted_turf = texture(grain, location * 0.052).rgb;
	float fine = texture(grain, location * 0.23).g;
	float meadow = smoothstep(0.27, 0.75, broad * 0.58 + patch * 0.42);
	vec3 base = COLOR.rgb * 0.91;
	vec3 cool_grass = base * vec3(0.88, 0.96, 0.84);
	vec3 sunlit_grass = base * vec3(1.02, 1.06, 0.88);
	vec3 color = mix(cool_grass, sunlit_grass, meadow);
	float turf_cover = smoothstep(-8.0, 15.0, altitude) * (1.0 - smoothstep(146.0, 198.0, altitude));
	vec3 illustrated_grass = painted_turf * vec3(1.20, 1.10, 1.12);
	color = mix(color, illustrated_grass, turf_cover * 0.30);
	color *= 0.95 + (fine - 0.5) * 0.14;
	color *= 0.96 + (patch - 0.5) * 0.15;
	color = mix(color, color * vec3(0.91, 1.025, 0.82), smoothstep(0.50, 0.82, clover_patch) * 0.18);
	float dry_speckle = smoothstep(0.70, 0.91, field_noise(location * 0.19 + vec2(53.0, 7.0)));
	vec3 dry_blades = color * vec3(1.08, 1.02, 0.84);
	color = mix(color, dry_blades, dry_speckle * 0.12);
	float steepness = 1.0 - smoothstep(0.58, 0.88, terrain_normal.y);
	float highland_rock = smoothstep(48.0, 104.0, altitude) * 0.28;
	float exposed_rock = clamp(steepness * 0.72 + highland_rock, 0.0, 0.76);
	vec3 stone = mix(color * vec3(0.74, 0.68, 0.58), vec3(0.61, 0.63, 0.61), smoothstep(62.0, 118.0, altitude));
	stone *= 0.96 + (broad - 0.5) * 0.12 + (fine - 0.5) * 0.05;
	color = mix(color, stone, exposed_rock);
	float snow_line = smoothstep(132.0, 184.0, altitude) * smoothstep(0.28, 0.80, terrain_normal.y);
	vec3 snow = mix(vec3(0.72, 0.78, 0.77), vec3(0.91, 0.88, 0.79), broad * 0.58 + patch * 0.42);
	color = mix(color, snow, snow_line * 0.62);
	ALBEDO = color;
	ROUGHNESS = 0.97;
	SPECULAR = 0.08;
}
