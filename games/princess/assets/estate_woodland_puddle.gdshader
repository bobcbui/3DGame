shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform float daylight = 1.0;

void fragment() {
	vec2 radial = UV * 2.0 - 1.0;
	float shape = length(radial) + sin(UV.x * 29.0 + UV.y * 13.0) * 0.039;
	float ripple = sin(dot(radial, vec2(18.0, 14.0)) + TIME * 1.7 + sin(radial.y * 14.0 - TIME * 0.61));
	float reflection = pow(1.0 - abs(dot(VIEW, NORMAL)), 2.3);
	vec3 ground = vec3(0.31, 0.37, 0.27);
	vec3 sky = vec3(0.62, 0.77, 0.86) * (0.95 + ripple * 0.05);
	ALBEDO = mix(ground, sky, 0.27 + reflection * 0.67) * mix(vec3(0.37, 0.51, 0.72), vec3(1.0), daylight);
	ALPHA = (1.0 - smoothstep(0.73, 0.98, shape)) * (0.48 + reflection * 0.36);
}
