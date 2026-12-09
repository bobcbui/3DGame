shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
uniform vec4 ink : source_color;
varying vec3 local_pos;
void vertex() {
	local_pos = VERTEX;
}
void fragment() {
	float phase = local_pos.y * 35.0 + local_pos.x * 11.0 + sin(local_pos.z * 12.0 + local_pos.y * 4.0) * 2.5;
	float line = smoothstep(0.81, 0.98, sin(phase));
	ALBEDO = ink.rgb;
	ALPHA = line * 0.82;
}
