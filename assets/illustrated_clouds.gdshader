shader_type sky;

uniform vec4 zenith : source_color = vec4(0.20, 0.54, 0.84, 1.0);
uniform vec4 horizon : source_color = vec4(0.79, 0.88, 0.92, 1.0);
uniform vec4 cloud_shadow : source_color = vec4(0.64, 0.76, 0.84, 1.0);
uniform vec4 cloud_light : source_color = vec4(1.0, 0.97, 0.88, 1.0);

float hash2(vec2 cell) {
	vec3 seed = fract(vec3(cell.xyx) * vec3(0.1031, 0.1030, 0.0973));
	seed += dot(seed, seed.yzx + 33.33);
	return fract((seed.x + seed.y) * seed.z);
}

float noise2(vec2 p) {
	vec2 cell = floor(p);
	vec2 t = fract(p);
	t = t * t * (3.0 - 2.0 * t);
	return mix(mix(hash2(cell), hash2(cell + vec2(1.0, 0.0)), t.x),
		mix(hash2(cell + vec2(0.0, 1.0)), hash2(cell + 1.0), t.x), t.y);
}

float clouds(vec2 p) {
	return 0.55 * noise2(p) + 0.28 * noise2(p * 2.07 + 2.7)
		+ 0.12 * noise2(p * 4.13 - 1.4) + 0.05 * noise2(p * 8.36);
}

void sky() {
	float y = EYEDIR.y;
	vec3 base = mix(horizon.rgb, zenith.rgb, smoothstep(-0.04, 0.62, y));
	vec2 p = EYEDIR.xz * (4.0 / (0.28 + max(y, 0.0))) + vec2(1.8, 6.3);
	float n = clouds(p);
	float bank = smoothstep(0.46, 0.59, n) * smoothstep(-0.005, 0.07, y);
	float light = smoothstep(-0.02, 0.13, n - clouds(p - vec2(0.24, 0.2)));
	COLOR = mix(base, mix(cloud_shadow.rgb, cloud_light.rgb, 0.27 + 0.73 * light), bank);
}
