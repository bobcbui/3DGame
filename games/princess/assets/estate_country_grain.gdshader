shader_type spatial;
render_mode cull_disabled;

uniform vec3 lower : source_color = vec3(0.62, 0.57, 0.31);
uniform vec3 upper : source_color = vec3(0.89, 0.73, 0.33);
varying float tip;
varying float wind_shade;

void vertex() {
	vec3 spot = (MODEL_MATRIX * vec4(0, 0, 0, 1)).xyz;
	float drift = TIME * 1.78 - dot(spot.xz, vec2(0.41, 0.16));
	tip = max(VERTEX.y, 0.0);
	float flex = tip * tip;
	wind_shade = 0.5 + 0.5 * sin(drift);
	VERTEX.x += flex * (0.098 * sin(drift) + 0.052 * sin(drift * 2.57));
	VERTEX.z += flex * 0.053 * sin(drift * 1.47 + 0.77);
}

void fragment() {
	ALBEDO = mix(lower, upper, smoothstep(0.32, 0.69, tip)) * (0.83 + 0.23 * wind_shade);
	ROUGHNESS = 0.94;
	SPECULAR = 0.13;
	AO = mix(0.77, 1.0, smoothstep(0.0, 0.40, tip));
}
