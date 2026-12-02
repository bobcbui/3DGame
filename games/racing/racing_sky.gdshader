shader_type sky;

void sky() {
	float height = EYEDIR.y;
	float angle = atan(EYEDIR.z, EYEDIR.x);
	vec3 blues = mix(vec3(0.65, 0.38, 0.42), vec3(0.10, 0.16, 0.30), smoothstep(-0.01, 0.40, height));
	blues = mix(blues, vec3(0.13, 0.22, 0.34), smoothstep(0.01, 0.32, -height));
	float sweep = 0.23 + sin(angle * 3.2 - 0.4) * 0.051 + sin(angle * 6.1 + 0.8) * 0.028;
	float local_band = height - sweep;
	float canopy = 1.0 - smoothstep(0.19, 1.27, abs(angle));
	float edge = exp(-abs(local_band) * 44.0);
	float curtain = smoothstep(-0.012, 0.020, local_band) * exp(-max(local_band, 0.0) * 10.5);
	float strands = 0.71 + sin(angle * 67.0 + 3.0 * sin(angle * 16.0)) * 0.13 + sin(angle * 128.0) * 0.074;
	blues += vec3(0.09, 0.43, 0.37) * (edge * 0.56 + curtain * strands) * canopy;
	blues += vec3(0.19, 0.13, 0.25) * exp(-abs(height - sweep - 0.084) * 21.0) * canopy;
	vec3 moon_direction = normalize(vec3(0.92, 0.18, 0.32));
	float moon = smoothstep(0.9988, 0.9992, dot(EYEDIR, moon_direction));
	COLOR = mix(blues, vec3(0.98, 0.89, 0.77), moon * 0.88);
}
