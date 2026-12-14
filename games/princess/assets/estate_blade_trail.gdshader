shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;

uniform float age;
uniform float life;
uniform vec3 tint : source_color = vec3(.98,.57,.32);

void fragment() {
	float t = clamp((age - UV.x) / life, 0., 1.);
	float y = UV.y;
	float fade = 1. - smoothstep(.15, 1., t);
	float rim = 1. - smoothstep(.045, .13, y);
	float glow = pow(1. - y, 2.4);
	float stroke = 1. - smoothstep(.015, .066, abs(y - (.29 + .22*t)));
	float inner = 1. - smoothstep(.014, .038, abs(y - (.65 - .23*t)));
	float flick = smoothstep(.3,.8,cos(88.*UV.x + y*4.));
	vec3 ivory = vec3(1.,.973,.84);
	ALBEDO = mix(tint, ivory, .87*rim + .42*stroke + .15*glow);
	ALPHA = fade * min(.97, .61*rim + .54*glow + .54*stroke*fade + .54*inner*flick);
}
