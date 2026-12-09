shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

void fragment() {
	vec2 edge = min(UV, vec2(1.0) - UV);
	float fade = smoothstep(0.0, 0.25, edge.x) * smoothstep(0.0, 0.36, edge.y);
	float drift = sin(UV.x * 13.0 + UV.y * 7.0 - TIME * 0.29);
	float folds = sin(UV.x * 27.0 - UV.y * 4.0 - TIME * 0.47);
	ALBEDO = vec3(0.49, 0.68, 0.72);
	ALPHA = fade * (0.115 + drift * 0.045 + folds * 0.025);
}
