shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform float age = 0.;
varying vec3 ink;
varying float opacity;
void vertex() {
	float u = UV.x;
	float v = UV.y;
	float seed = UV2.y;
	if (UV2.x < .5) {
		float phase = clamp((age-.015*seed)/.31,0.,1.);
		float head = smoothstep(u-.20,u+.08,.46+phase*1.65);
		float fade = 1.-smoothstep(.20+.76*u, .55+.45*u,phase);
		opacity = head*fade*(.97-.12*seed)*smoothstep(0.,.12,u);
		ink = mix(vec3(.10,.43,.64),vec3(1.,.64,.18),step(.5,seed));
		VERTEX.y += .29*phase;
	} else {
		float t = clamp((age-.054*seed)/(.38+.15*seed),0.,1.);
		float angle = seed*29.+t*(4.+seed*3.);
		float pitch = seed*17.+t*3.;
		vec3 axis = vec3(cos(angle)*cos(pitch),sin(pitch),sin(angle)*cos(pitch));
		vec3 width = vec3(-sin(angle),0.,cos(angle));
		float bend = sin(PI*u);
		VERTEX.xz *= 1.47 - 1.09*pow(1.-t,2.);
		VERTEX.y += .18 + (.46+.71*fract(seed*11.))*t*(2.7-2.65*t);
		VERTEX += (axis*(u-.48) + width*(v*.158+.12)*bend)*(.18+.17*seed);
		opacity = smoothstep(.0,.11,t)*(1.-smoothstep(.58,1.,t));
		ink = mix(vec3(.82,.44,.09),vec3(.35,.74,1.),step(.52,seed));
	}
}
void fragment() {
	float edge = abs(UV.y);
	ALBEDO = mix(vec3(1.,.99,.81),ink,smoothstep(.06,.64,edge));
	ALPHA = opacity*(1.-.72*edge*edge);
}
