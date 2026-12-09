uniform sampler2D painted_horizon : source_color, filter_linear, repeat_disable;
vec3 painted_landscape(vec3 direction) {
	float bearing = atan(direction.x, direction.z) / TAU;
	// Reflect the panorama at its edges to give every bearing a continuous horizon.
	float u = abs(fract(bearing + 0.42) * 2.0 - 1.0);
	float elevation = asin(clamp(direction.y,-1.0,1.0));
	float v = clamp(0.765 - elevation * 1.10, 0.002, 0.998);
	vec3 sky_color = texture(painted_horizon, vec2(u, v)).rgb;
	vec3 pole = texture(painted_horizon, vec2(0.5, 0.006)).rgb;
	// Below the painted shoreline the sky plate ends. A high lookout sees
	// open water here; fade the last painted row before it would stretch.
	vec3 sea_haze = mix(vec3(.31,.52,.65),vec3(.34,.51,.61),smoothstep(.26,.72,-elevation));
	sky_color = mix(sky_color,sea_haze,smoothstep(.045,.175,-elevation));
	return mix(sky_color, pole, smoothstep(0.60, 1.15, elevation));
}
