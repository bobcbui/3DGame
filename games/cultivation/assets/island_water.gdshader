shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled, unshaded;

varying vec2 water_position;

void vertex() {
	water_position = VERTEX.xz;
}

void fragment() {
	vec2 p = water_position;
	float depth = COLOR.r;
	float sea = COLOR.g;
	float tide = sin(p.x * 0.85 + p.y * 0.39 + TIME * 1.35);
	float swell = cos(p.x * 0.26 - p.y * 1.27 - TIME * 1.45);
	float grains = sin(p.x * 2.66 + p.y * 2.87 + tide * 1.34 + TIME * 1.2);
	float glint = smoothstep(0.81, 1.0, tide * 0.47 + swell * 0.38 + grains * 0.15);
	float ripples = sin(p.x * 5.6 - p.y * 4.3 + swell * 2.4 + TIME * 2.2);
	float foam = (1.0 - smoothstep(0.032, 0.21, depth)) * smoothstep(0.19, 0.92, abs(tide));
	vec3 shelf = mix(vec3(0.32, 0.62, 0.52), vec3(0.24, 0.66, 0.66), sea);
	vec3 deep = mix(vec3(0.085, 0.36, 0.41), vec3(0.085, 0.32, 0.48), sea);
	vec3 water = mix(shelf, deep, smoothstep(0.02, 0.83, depth));
	ALBEDO = mix(water * (0.985 + ripples * 0.015), vec3(0.78, 0.95, 0.91), glint * 0.42 + foam * 0.28);
	ALPHA = mix(0.42, mix(0.93, 1.0, sea), smoothstep(0.02, 0.91, depth)) + foam * 0.09;
}
