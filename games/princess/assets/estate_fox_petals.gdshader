shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
uniform float profile[9];
uniform float distance_m;
uniform float age = 0.0;
varying vec4 ink;

float ground(float u) {
	float k = clamp(u,0.,1.)*8.;
	int j = min(int(k),7);
	return mix(profile[j],profile[j+1],k-float(j));
}

void vertex() {
	float seed=UV2.y;
	float u=UV.x;
	float across=UV.y;
	vec3 ember=vec3(1.,.215,.044);
	vec3 silk=vec3(1.,.93,.57);
	vec3 tip=vec3(1.,.56,.18);
	if (UV2.x<.5) {
		float side=seed<.5 ? -1. : 1.;
		float inner=abs(seed-.5)<.3 ? 1. : 0.;
		float t=clamp(age/.31,0.,1.);
		float q=.06+.20*inner+.06*side+(.72-.24*inner)*u+.18*t;
		float wave=sin(3.14159*u);
		float arc=3.14159*(u+.21*inner-.12*t);
		float curl=.16+(.56+.17*t)*sin(arc)+.21*t;
		float thick=(.052-.029*inner)*wave*(1.-t);
		float height=.19+.41*wave+.16*inner+.31*t;
		VERTEX=vec3(side*(curl+.73*across*thick),ground(q)+height+across*thick,q*distance_m);
		ink=vec4(mix(ember,silk,max(inner,.84*wave)),wave*(1.-smoothstep(.0,.76,t-.29*u)));
	} else {
		// Faceted, folded petals spin on the way up and fan out on descent.
		float t=clamp((age-.035*seed)/(.51+.17*seed),0.,1.);
		float turn=seed*56.55;
		float spin=turn+t*(6.+4.*seed);
		float q=.16+.84*fract(seed*3.71);
		float lift=t*(1.-t);
		float flow=.28+.99*t;
		float size=(.121+.084*seed)*(1.-smoothstep(.62,1.,t));
		vec3 p=vec3(cos(turn)*flow,ground(q)+.14+lift*(2.2+2.6*seed),q*distance_m+.37*flow*sin(turn));
		vec3 axis=vec3(cos(spin),.70*sin(turn+3.*t),sin(spin));
		vec3 folded=vec3(-sin(spin),cos(turn+8.*t),cos(spin));
		float shape=sin(3.14159*u)*(.29+.22*u);
		VERTEX=p+size*((u-.5)*axis+shape*across*folded+vec3(0.,.18*u*u,0.));
		ink=vec4(mix(ember,silk,.12+u*.88),.94*(1.-smoothstep(.65,1.,t)));
	}
}
void fragment() {
	ALBEDO=ink.rgb;
	ALPHA=ink.a;
}
