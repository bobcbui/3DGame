shader_type spatial;
render_mode cull_disabled;

uniform float daylight = 1.0;
uniform vec3 sun_direction = vec3(0.0, 1.0, 0.0);

void fragment() {
	float knots = sin(UV.x * 21.0 + UV.y * 3.8) * sin(UV.x * 54.0 - UV.y * 4.0);
	float fissures = smoothstep(0.17, 0.82, knots);
	float bands = sin(UV.y * 27.0 + 0.8 * sin(UV.x * 36.0));
	float melt = smoothstep(0.78, 0.99, sin(UV.y * 82.0 - TIME * 1.56 + UV.x * 17.0));
	vec3 core = mix(vec3(0.30, 0.51, 0.65), vec3(0.58, 0.80, 0.89), fissures);
	vec3 powder = vec3(0.82, 0.91, 0.93);
	ALBEDO = mix(core, powder, smoothstep(0.43,0.90,bands)*0.62);
	EMISSION = core * (0.045 + melt * 0.075) * daylight;
	ROUGHNESS = 0.33 + 0.21 * fissures;
	SPECULAR = 0.49;
}
