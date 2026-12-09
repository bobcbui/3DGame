shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

void fragment() {
	float up = UV.y;
	float span = smoothstep(0.05, 0.36, up) * (1.0 - smoothstep(0.73, 0.98, up));
	float orientation = abs(dot(normalize(NORMAL), VIEW));
	ALBEDO = vec3(0.58, 0.82, 0.77);
	ALPHA = span * smoothstep(0.12, 0.63, orientation) * 0.085;
}
