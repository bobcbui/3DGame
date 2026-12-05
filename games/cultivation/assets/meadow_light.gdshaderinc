// Cool diffuse color in skylight, with a warmer yellow-green on sunlit grass.
varying float meadow_cover;
varying float snow_cover;

vec3 meadow_skylight(vec3 base, float cover) {
	return base * mix(vec3(1.0), vec3(0.93, 1.02, 1.08), cover);
}

void light() {
	float incidence = max(dot(NORMAL, LIGHT), 0.0);
	vec3 tint = LIGHT_IS_DIRECTIONAL ? mix(vec3(1.0), vec3(1.035, 1.005, 0.92), meadow_cover) : vec3(1.0);
	incidence *= 1.0 - 0.19 * meadow_cover * smoothstep(0.25, 0.85, incidence);
	incidence *= 1.0 - .26 * snow_cover;
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * tint * incidence / PI;
}
