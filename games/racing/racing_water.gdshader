shader_type spatial;
render_mode cull_disabled;

varying vec2 world_xz;

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float wave = sin(world_xz.x * 0.31 - world_xz.y * 0.56 + TIME * 1.4);
	float chop = sin(world_xz.x * 1.46 + world_xz.y * 0.49 - TIME * 2.0);
	float sheen = smoothstep(0.69, 0.99, wave * 0.66 + chop * 0.34);
	ALBEDO = mix(vec3(0.065, 0.21, 0.31), vec3(0.19, 0.47, 0.54), sheen * 0.48);
	ROUGHNESS = 0.35;
}
