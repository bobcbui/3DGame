shader_type spatial;
render_mode cull_disabled;

varying vec3 leaf_normal;

void vertex() {
	leaf_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	float rustle = sin(TIME * 1.16 + VERTEX.x * 0.81 + VERTEX.z * 0.38);
	VERTEX.xz += vec2(.026, .039) * rustle * UV.x * UV.x;
}

void fragment() {
	vec3 leaf = COLOR.rgb;
	float exposure = smoothstep(.17, .55, leaf.g);
	float vein_distance = abs(UV.y - .5);
	float main_vein = 1.0 - smoothstep(.012, .026 + fwidth(UV.y), vein_distance);
	float feather = 1.0 - smoothstep(.018, .046 + fwidth(UV.x), abs(fract(UV.x * 5.0 - vein_distance * 1.7) - .5));
	float veins = main_vein * .083 + feather * .026 * (1.0 - smoothstep(.11, .34, vein_distance));
	float sky_side = .75 + .25 * abs(leaf_normal.y);
	ALBEDO = leaf * mix(vec3(.84, .98, 1.05), vec3(1.07, 1.04, .91), exposure) * (1.0 + veins);
	EMISSION = leaf * vec3(.78, .95, 1.07) * sky_side * mix(.23, .63, exposure);
	AO = mix(.83, 1.0, exposure);
	ROUGHNESS = .85;
	SPECULAR = .19;
}

void light() {
	float incidence = abs(dot(NORMAL, LIGHT));
	float scattered = mix(.29, .91, smoothstep(0.0, .89, incidence));
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * scattered / PI;
}
