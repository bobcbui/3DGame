shader_type spatial;
render_mode cull_disabled;

float trail_hash(vec2 p) {
	p = fract(p * vec2(0.1271, 0.3117));
	p += dot(p, p.yx + 19.19);
	return fract(p.x * p.y);
}

float trail_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = trail_hash(cell);
	float b = trail_hash(cell + vec2(1.0, 0.0));
	float c = trail_hash(cell + vec2(0.0, 1.0));
	float d = trail_hash(cell + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	float broad = trail_noise(UV * vec2(0.055, 0.38));
	float grain = trail_noise(UV * vec2(1.7, 7.5));
	vec3 earth = mix(vec3(0.38, 0.29, 0.20), vec3(0.57, 0.45, 0.31), broad);
	float chips = smoothstep(.74,.88,trail_noise(UV*vec2(7.,13.)));
	ALBEDO = earth * (.83 + grain*.29 - chips*.18);
	ROUGHNESS = 0.94;
	SPECULAR = 0.16;
}
