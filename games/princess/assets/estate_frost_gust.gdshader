shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
uniform float age = 0.;
varying float alpha;
varying vec3 tone;

void vertex() {
	float v = UV.y;
	float u = UV.x;
	if (UV2.x < .5) {
		float layer = UV2.y;
		float t = clamp((age-.024*layer)/.48,0.,1.);
		float speed = 1.-pow(1.-min(1.,t*1.91),3.);
		VERTEX.xz *= mix(.32,1.,speed);
		VERTEX.y = mix(.13,VERTEX.y,speed)+.32*t;
		float taper = smoothstep(.0,.2,u)*(1.-smoothstep(.83,1.,u));
		float lead = smoothstep(u-.25,u+.08,.23+speed);
		float tail = smoothstep(.04,.71,1.-t+.57*(u-.75));
		alpha = taper*lead*tail*(1.-smoothstep(.45,.95,t))*(.91-.16*layer);
		tone = mix(vec3(.019,.33,.71),vec3(.39,.99,1.),v*.5+.5);
	} else {
		float seed = UV2.y;
		float t = clamp((age-.052*seed)/(.58+.24*seed),0.,1.);
		float turn = seed*34.+t*4.8;
		float pitch = turn*.84+.46*sin(8.*t);
		vec3 axis = vec3(cos(turn)*cos(pitch),sin(pitch),sin(turn)*cos(pitch));
		vec3 width = vec3(-sin(turn),0.,cos(turn));
		float length_scale = .14+.28*fract(seed*13.);
		float bend = sin(PI*u);
		float spread = 1.-pow(1.-t,4.);
		VERTEX.xz *= mix(.32,1.,spread);
		VERTEX.y = VERTEX.y*spread+.09+(.46+1.06*fract(seed*5.))*t*(2.3-1.64*t);
		VERTEX += (axis*(u-.45)+width*(.15*v+.17)*bend)*length_scale;
		alpha = smoothstep(.0,.09,t)*(1.-smoothstep(.56,1.,t));
		tone = mix(vec3(.04,.42,.85),vec3(.74,1.,1.),step(0.,v));
	}
}
void fragment() {
	float s = abs(UV.y);
	vec3 core = vec3(.92,1.,1.);
	ALBEDO = mix(tone,core,1.-smoothstep(.02,.34,s));
	ALPHA = alpha * (1.-.64*s*s);
}
