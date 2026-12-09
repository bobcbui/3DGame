shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never, cull_disabled;

uniform float motion = 0.0;
uniform float daylight = 1.0;

void fragment() {
	float tail = UV.y;
	float width = (0.12 + tail * 0.27);
	float trail = abs(UV.x - 0.5);
	float foam_line = 1.0 - smoothstep(0.005, 0.046 + tail * 0.022, abs(trail - width));
	float ripple = sin((tail * 9.0 - TIME * 0.72) * TAU + sin(UV.x * 32.0 - tail * 17.0) * 0.55);
	float trail_decay = smoothstep(0.0, 0.07, tail) * (1.0 - smoothstep(0.44, 0.98, tail));
	ALBEDO = mix(vec3(0.43,0.59,0.68),vec3(0.69,0.87,0.85),daylight);
	ALPHA = foam_line * (0.24 + 0.45 * smoothstep(0.04,0.89,ripple)) * trail_decay * motion;
}
