shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;

varying vec3 world_point;
uniform sampler2D depth_survey : filter_linear, repeat_disable;
uniform vec2 survey_origin;
uniform vec2 survey_extent = vec2(432.0, 360.0);
uniform float rain_intensity = 0.0;
uniform float night_amount : hint_range(0.0, 1.0) = 0.0;

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_point.xz;
	vec2 uv = (p - survey_origin) / survey_extent;
	bool covered = all(greaterThanEqual(uv, vec2(0.0))) && all(lessThanEqual(uv, vec2(1.0)));
	vec2 survey_size = vec2(textureSize(depth_survey, 0));
	float water_depth = covered ? texture(depth_survey, (uv * (survey_size - 1.0) + 0.5) / survey_size).r : 5.4;
	float swell = sin(p.x * 0.26 - p.y * 0.45 + TIME * 1.44);
	float chop = sin(p.x * 1.17 + p.y * 0.72 - TIME * 2.25);
	float small = sin(p.x * 1.9 - p.y * 1.6 + TIME * 2.05);
	float offshore = smoothstep(0.30, 4.8, water_depth);
	vec3 shallows = mix(vec3(0.11, 0.51, 0.48), vec3(0.07, 0.23, 0.31), night_amount);
	vec3 ocean = mix(vec3(0.035, 0.25, 0.34), vec3(0.025, 0.10, 0.19), night_amount);
	vec3 n = normalize(vec3(swell * 0.14 + small * 0.04, 1.0, chop * 0.10));
	float glint = pow(max(dot(reflect(normalize(vec3(0.43, -0.68, -0.60)), n),
		normalize(CAMERA_POSITION_WORLD - world_point)), 0.0), 25.0);
	float line = sin(water_depth * 8.2 - TIME * 1.55 + swell * 0.75);
	float foam = smoothstep(0.82, 0.99, line) * (1.0 - smoothstep(0.23, 0.94, water_depth));
	foam *= 0.58 + 0.42 * sin(p.x * 0.41 + p.y * 0.80 + TIME * 0.48);
	ALBEDO = mix(shallows, ocean, offshore) * (0.94 + swell * 0.045 + chop * 0.042)
			+ vec3(0.90, 0.75, 0.51) * glint * mix(0.45, 0.16, rain_intensity) * mix(1.0, 0.15, night_amount)
			+ vec3(0.64, 0.91, 0.88) * foam * mix(0.42, 0.23, night_amount);
	ALBEDO *= mix(1.0, 0.86, rain_intensity);
	ROUGHNESS = mix(0.27, 0.49, rain_intensity);
	ALPHA = mix(0.73, 0.98, offshore);
}
