shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;

void fragment() {
	float edge = smoothstep(0.0, 0.30, min(UV.x, 1.0 - UV.x));
	float ripples = sin(UV.x * 39.0 + sin(UV.y * 12.0 + TIME * 4.0) * 1.2);
	float foam = smoothstep(0.36, 0.93, ripples);
	ALBEDO = mix(vec3(0.31, 0.64, 0.64), vec3(0.83, 0.96, 0.94), foam);
	ROUGHNESS = 0.31;
	SPECULAR = 0.59;
	ALPHA = edge * mix(0.61, 0.92, foam);
}
