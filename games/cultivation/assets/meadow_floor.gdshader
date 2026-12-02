shader_type spatial;
render_mode specular_disabled, world_vertex_coords;
varying vec2 field;
varying float elevation;
uniform sampler2D ground_trails : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform bool has_ground_trails = false;
uniform float trail_origin = -96.0;
uniform float trail_span = 192.0;
void vertex() {
	field = VERTEX.xz;
	elevation = VERTEX.y;
}
void fragment() {
	// Groups of broad, soft brush marks carry the grass color past its geometry range.
	vec2 p = field * vec2(0.86, 1.16);
	float wash = sin(0.88 * p.x + 1.4 * sin(0.63 * p.y)) * cos(0.50 * p.y - 0.37 * p.x);
	float strokes = sin(5.0 * p.y + 2.1 * p.x + sin(2.3 * p.x)) * cos(0.92 * p.x - 0.76 * p.y);
	float verge = smoothstep(1.1, 2.9, abs(field.x + 4.0 * sin(0.08 * field.y)));
	vec3 hue = mix(vec3(0.96, 1.01, 1.025), vec3(1.065, 1.02, 0.94), 0.5 + 0.5 * wash);
	vec3 grass = COLOR.rgb * mix(vec3(1.0), hue * (0.98 + 0.052 * wash + 0.016 * strokes), verge);
	if (has_ground_trails) {
		float trail = texture(ground_trails, (field - vec2(trail_origin)) / trail_span).r;
		vec3 soil = vec3(0.62, 0.55, 0.425) * (0.97 + 0.056 * wash + 0.028 * strokes);
		grass = mix(grass, soil, smoothstep(0.14, 0.96, trail) * 0.85);
	}
	vec3 sand = vec3(0.65, 0.60, 0.44) * (0.95 + strokes * 0.045);
	vec3 bed = mix(vec3(0.22, 0.34, 0.33), sand, smoothstep(-3.5, -2.16, elevation));
	ALBEDO = mix(bed, grass, smoothstep(-2.06, -1.71, elevation));
	ROUGHNESS = 1.0;
}
