shader_type sky;

float lattice(vec2 p) {
	return fract(sin(dot(p, vec2(61.7, 93.1))) * 19827.17);
}

float cloud_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 part = fract(p);
	part = part * part * (3.0 - 2.0 * part);
	return mix(mix(lattice(cell), lattice(cell + vec2(1.0, 0.0)), part.x),
		mix(lattice(cell + vec2(0.0, 1.0)), lattice(cell + 1.0), part.x), part.y);
}

void sky() {
	float height = EYEDIR.y;
	vec3 horizon = vec3(0.92, 0.57, 0.49);
	vec3 zenith = vec3(0.32, 0.23, 0.51);
	vec3 dusk = mix(horizon, zenith, smoothstep(-0.045, 0.39, height));
	dusk = mix(dusk, vec3(0.33, 0.27, 0.43), smoothstep(0.01, 0.42, -height));
	vec3 sun_direction = normalize(vec3(0.25, 0.15, -0.96));
	float alignment = max(dot(EYEDIR, sun_direction), 0.0);
	dusk += vec3(0.26, 0.12, 0.075) * pow(alignment, 20.0);
	float sun = smoothstep(0.9976, 0.9982, alignment);
	vec2 film = EYEDIR.xz / (0.28 + abs(height)) * vec2(2.3, 4.5);
	float mist = cloud_noise(film) * 0.69 + cloud_noise(film * 2.1 + vec2(7.4, -3.0)) * 0.31;
	float cloud = smoothstep(0.42, 0.65, mist) * smoothstep(-0.014, 0.08, height)
		* (1.0 - smoothstep(0.37, 0.62, height));
	COLOR = mix(dusk, vec3(0.98, 0.76, 0.67), cloud * 0.67);
	COLOR = mix(COLOR, vec3(1.0, 0.91, 0.73), sun);
}
