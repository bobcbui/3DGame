shader_type spatial;

void fragment() {
	// The longitudinal UV follows the whole circuit, keeping the rubber on the road through bends.
	float center = 1.20 * sin(UV.y * 0.041) + 0.48 * sin(UV.y * 0.093);
	float lateral = abs(UV.x - center);
	float tread = abs(lateral - 0.79);
	float shoulder = 1.0 - smoothstep(0.09, 0.33 + fwidth(tread), tread);
	float rubber = shoulder * smoothstep(-0.55, 0.45, sin(UV.y * 0.084) + 0.26 * sin(UV.y * 0.43));
	vec2 grit_cell = floor(UV * 31.0);
	float grit = fract(sin(dot(grit_cell, vec2(13.7, 47.1))) * 17923.81);
	float fade = 1.0 - smoothstep(0.015, 0.10, length(fwidth(UV)));
	ALBEDO = mix(vec3(0.135, 0.14, 0.18), vec3(0.073, 0.077, 0.105), rubber * 0.73)
		+ (grit - 0.5) * 0.025 * fade;
	ROUGHNESS = 0.87 - rubber * 0.15;
}
