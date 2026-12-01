shader_type spatial;
render_mode specular_disabled, world_vertex_coords;
varying vec2 field;
void vertex() {
	field = VERTEX.xz;
}
void fragment() {
	// Groups of broad, soft brush marks carry the grass color past its geometry range.
	vec2 p = field * vec2(0.86, 1.16);
	float wash = sin(0.88 * p.x + 1.4 * sin(0.63 * p.y)) * cos(0.50 * p.y - 0.37 * p.x);
	float strokes = sin(5.0 * p.y + 2.1 * p.x + sin(2.3 * p.x)) * cos(0.92 * p.x - 0.76 * p.y);
	float verge = smoothstep(1.1, 2.9, abs(field.x + 4.0 * sin(0.08 * field.y)));
	vec3 hue = mix(vec3(0.96, 1.01, 1.025), vec3(1.065, 1.02, 0.94), 0.5 + 0.5 * wash);
	ALBEDO = COLOR.rgb * mix(vec3(1.0), hue * (0.98 + 0.052 * wash + 0.016 * strokes), verge);
	ROUGHNESS = 1.0;
}
