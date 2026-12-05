shader_type spatial;
render_mode cull_disabled;
uniform float flow = 1.0;
void fragment() {
	float travel = UV.y * .78 - TIME * (1.3 + flow);
	float wave = sin(travel * 5.2 + .9 * sin(UV.x * 10. + travel));
	float edge = smoothstep(.26,.5,abs(UV.x-.5));
	float foam = smoothstep(.83,.99,wave) * (.24 + .67 * edge);
	ALBEDO = mix(vec3(.11,.47,.46),vec3(.75,.91,.81),foam);
	ROUGHNESS = .35;
}
