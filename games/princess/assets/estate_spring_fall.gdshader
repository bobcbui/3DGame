shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

void fragment() {
	float vertical = UV.y;
	float weave = sin(UV.x * 57.0 + sin(UV.x * 91.0) * 0.97 + sin(vertical * 23.0 - TIME * 9.1) * 0.83);
	float spray = sin(UV.x * 124.0 + vertical * 44.0 - TIME * 17.0 + weave);
	float whitewater = smoothstep(-0.42, 1.26, weave * 0.62 + spray * 0.76);
	float width = mix(0.24, 0.50, smoothstep(0.14, 0.95, vertical));
	float edge = 1.0 - smoothstep(width * 0.67, width, abs(UV.x - 0.5) + spray * 0.024);
	float top = smoothstep(0.0, 0.27, vertical);
	ALBEDO = mix(vec3(0.22, 0.45, 0.54), vec3(0.68, 0.86, 0.89), whitewater);
	ALPHA = edge * (0.12 + whitewater * 0.65) * top;
}
