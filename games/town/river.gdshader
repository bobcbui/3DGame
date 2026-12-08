shader_type spatial;
render_mode unshaded;

varying vec3 world_point;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_point.xz;
	float bank = (4.3 + sin(p.y / 2.6 * 0.23 + 0.2) * 1.7 + cos(p.y / 2.6 * 0.47) * 0.55) * 2.6;
	float depth = bank - p.x;
	float near_bank = 1.0 - smoothstep(0.0, 7.5, depth);
	float ripple = sin(p.y * 2.0 + sin(p.x * 0.68 + TIME * 0.31) * 1.15 + TIME * 0.62);
	float glint = smoothstep(0.84, 0.97, ripple) * (0.4 + 0.6 * sin(p.x * 2.3 + p.y * 0.25));
	float foam = 1.0 - smoothstep(0.13, 0.32, abs(depth - 0.74 + ripple * 0.10));
	vec3 water = mix(vec3(0.31, 0.62, 0.66), vec3(0.49, 0.74, 0.70), near_bank);
	ALBEDO = water + vec3(0.13, 0.17, 0.14) * (max(glint, 0.0) * 0.29 + foam * 0.66);
}
