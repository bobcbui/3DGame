shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 spell_color : source_color = vec4(0.2, 0.9, 1.0, 1.0);
uniform float travel : hint_range(0.0, 1.0) = 0.0;
uniform float opacity : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float distance_from_core = abs(UV.y * 2.0 - 1.0);
	float behind = travel - UV.x;
	float arriving = smoothstep(-0.075, -0.008, behind);
	float near_head = 1.0 - smoothstep(0.0, 0.12, abs(behind));
	float tail = mix(0.38, 1.0, 1.0 - smoothstep(0.06, 0.74, behind));
	float aura = 1.0 - smoothstep(0.28, 1.0, distance_from_core);
	float core = 1.0 - smoothstep(0.10, 0.35, distance_from_core);
	float white_hot = (1.0 - smoothstep(0.0, 0.15, distance_from_core)) * (0.64 + 0.36 * near_head);
	ALBEDO = mix(spell_color.rgb * 0.72, mix(spell_color.rgb, vec3(1.0, 0.98, 0.93), white_hot), core);
	ALPHA = opacity * arriving * tail * (0.83 * core + 0.35 * aura * (1.0 - core));
}
