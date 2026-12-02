shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 sword_color : source_color = vec4(0.50, 0.98, 0.88, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float sweep = progress * 2.30 - UV.x;
	float reveal = smoothstep(-0.07, 0.045, sweep);
	float life = smoothstep(0.0, 0.07, progress) * (1.0 - smoothstep(0.48, 1.0, progress));
	float taper = smoothstep(0.0, 0.09, UV.x) * (1.0 - smoothstep(0.88, 1.0, UV.x));

	float body = smoothstep(0.0, 0.24, UV.y) * (1.0 - smoothstep(0.87, 1.0, UV.y));
	float cutting_edge = 1.0 - smoothstep(0.018, 0.15, abs(UV.y - 0.81));
	float filament = 1.0 - smoothstep(0.009, 0.051, abs(UV.y - 0.30 - 0.044 * sin(UV.x * 12.0)));
	filament *= smoothstep(-0.28, 0.71, sin(UV.x * 60.0 - progress * 14.0));
	float head = 1.0 - smoothstep(0.0, 0.23, abs(sweep));

	vec3 tint = sword_color.rgb;
	vec3 light = mix(tint * 0.41, tint, smoothstep(0.13, 0.78, UV.y));
	vec3 hot = mix(tint, vec3(1.0, 1.0, 0.96), 0.85);
	ALBEDO = mix(light, hot, max(cutting_edge, filament * 0.72) * (0.79 + 0.21 * head));
	ALPHA = reveal * life * taper * clamp(0.72 * body + 0.30 * cutting_edge + 0.27 * filament, 0.0, 1.0);
}
