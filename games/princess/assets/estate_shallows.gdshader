shader_type spatial;
render_mode cull_disabled;
varying vec2 world_xz;
varying float depth;

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	depth = COLOR.r;
}

void fragment() {
	float ripples = sin(world_xz.x * 3.2 + world_xz.y * 1.9 + TIME * 1.4 + sin(world_xz.y * 0.8));
	float flecks = smoothstep(0.88, 1.0, ripples) * smoothstep(0.3, 0.96, cos(world_xz.y * 2.3 - TIME * 0.65));
	ALBEDO = mix(vec3(0.22, 0.32, 0.21), vec3(0.032, 0.22, 0.205), smoothstep(0.08, 0.75, depth)) + vec3(0.06, 0.095, 0.08) * flecks;
	ROUGHNESS = 0.34;
	ALPHA = smoothstep(0.0, 0.22, depth) * mix(0.40, 0.83, depth);
}
