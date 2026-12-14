shader_type spatial;
render_mode cull_back;

// X is the simulation windup, Y the afterglow. Only the two fist surfaces
// receive a nonzero pulse. Coordinates follow the stone through its arc.
uniform vec2 pulse = vec2(0.0);
varying vec3 stone;

void vertex() {
	stone = VERTEX;
}

void fragment() {
	vec3 paint = COLOR.rgb;
	vec3 bounce = sqrt(max(paint, vec3(0.0)));
	float sky = smoothstep(-0.38, 0.52, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float bevel = smoothstep(0.42, 0.92, rim);
	ALBEDO = paint * 0.69 + bounce * 0.34 + vec3(0.009, 0.016, 0.022);
	ROUGHNESS = 0.63;
	SPECULAR = 0.24;
	EMISSION = bounce * (0.13 + 0.105 * sky) + bevel * vec3(0.036, 0.065, 0.084);

	if (pulse.y > 0.0) {
		// Mirror the sculpted gemstone on the opposite face, exposed when
		// raised. A thin octagonal edge sends four veins into the centre.
		// Tilt the projection over the finger bevel so it stays centred
		// when the wrists roll towards the player.
		vec2 p = vec2(stone.x, stone.y + 0.111 - 0.48 * (stone.z + 0.17)) / vec2(0.15, 0.144);
		vec2 q = abs(p);
		float shell = max(max(q.x, q.y), (q.x + q.y) * 0.708);
		float crystal = dot(q, vec2(1.13, 0.86));
		float aa = clamp(fwidth(shell), 0.012, 0.11);
		float lip = 1.0 - smoothstep(0.018, 0.061 + aa, abs(shell - 0.82));
		float crest = 1.0 - smoothstep(0.018, 0.055 + aa, abs(crystal - 0.485));
		float split = abs(q.y - 0.54 * q.x - 0.108);
		float vein = (1.0 - smoothstep(0.014, 0.05 + aa, split)) * smoothstep(0.32, 0.55, shell);
		float gem = 1.0 - smoothstep(0.29 - aa, 0.31 + aa, crystal);
		float facet = smoothstep(-aa, aa, p.x * 0.8 - p.y);
		float back = 1.0 - smoothstep(-0.115, -0.036, stone.z);
		float heat = smoothstep(0.10, 0.64, pulse.x) * pulse.y;
		float flow = smoothstep(0.27, 0.74, pulse.x);
		float surge = smoothstep(0.60, 0.9, pulse.x);
		float band = 1.0 - smoothstep(0.015, 0.16 + aa, abs(shell - (0.85 - 0.84 * flow)));
		float trace = max(crest * (0.25 + flow), vein * (0.35 + 0.72 * flow));
		float lines = max(lip * 0.78, trace) + gem * (0.64 + facet * 0.5) * flow;
		float focus = (lines + band * 0.52) * back;
		vec3 gold = mix(vec3(1.0, 0.39, 0.048), vec3(1.0, 0.80, 0.35), surge);
		EMISSION += heat * (gold * (focus + 0.56 * bevel)
				+ vec3(0.22, 0.065, 0.009) * (0.32 + 0.72 * surge + rim));
	}
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	vec3 tone = mix(vec3(0.16, 0.21, 0.32), vec3(0.55, 0.60, 0.68), smoothstep(-0.18, 0.02, nl));
	tone = mix(tone, vec3(0.89, 0.93, 1.0), smoothstep(0.29, 0.46, nl));
	DIFFUSE_LIGHT += tone * LIGHT_COLOR * ATTENUATION / PI;
	float edge = smoothstep(0.966, 0.995, dot(NORMAL, normalize(LIGHT + VIEW)));
	SPECULAR_LIGHT += 0.046 * edge * LIGHT_COLOR * ATTENUATION;
}
