shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float strength = 0.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float contact = 1.0 - smoothstep(0.04, 1.0, dot(p,p));
	ALBEDO = vec3(0.12, 0.16, 0.11);
	ALPHA = contact * contact * strength;
}
