shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float age;
varying float strength;
varying vec3 tint;

void vertex() {
	float seed = UV2.y;
	float j = fract(seed*13.213);
	vec2 quad = vec2(0.);
	vec3 p;
	vec3 side = normalize(vec3(-VERTEX.z,0.,VERTEX.x));
	if (UV2.x<.5) {
		// Arches turn their tips down as they open, like the cap's fringe.
		float t = clamp((age-.053*j)/(.39+.12*j),0.,1.);
		float spread = 1.-pow(1.-t,3.);
		float u = UV.x;
		float bell = sin(PI*u);
		p = VERTEX*(.13+.87*spread)*u;
		p.y += .074+(.48+.44*j)*bell + (1.-spread)*.61*u;
		p += side*(.07*bell+.12*UV.y*(.24+bell));
		strength = smoothstep(.0,.14,t)*smoothstep(u-.29,u+.012,spread*1.83)*(1.-smoothstep(.31+.23*u,1.,t));
		tint = mix(vec3(1.,.16,.054),vec3(1.,.58,.1),j);
	} else {
		float t = clamp((age-.088*j)/(.51+.18*j),0.,1.);
		float spread = 1.-pow(1.-t,2.);
		p = VERTEX*(.17+.83*spread);
		p += side*(.093*sin(seed*17.+t*6.)*spread);
		p.y += .11+(.43+.81*j)*t*(3.42-2.84*t);
		quad = vec2(2.*UV.x-1.,UV.y)*(.05+.102*j)*(1.-.43*t);
		strength = smoothstep(.0,.13,t)*(1.-smoothstep(.48,1.,t));
		tint = mix(vec3(1.,.36,.036),vec3(1.,.87,.22),j);
	}
	vec4 view = MODELVIEW_MATRIX*vec4(p,1.);
	view.xy += quad;
	POSITION = PROJECTION_MATRIX*view;
}

void fragment() {
	if (UV2.x<.5) {
		float edge = smoothstep(.55,.96,abs(UV.y));
		float stripe = 1.-smoothstep(.04,.19,abs(UV.y));
		ALBEDO = mix(tint,vec3(1.,.96,.64),max(stripe,.84*edge));
		ALPHA = strength*(.34+.5*edge+.43*stripe);
	} else {
		vec2 p = vec2(2.*UV.x-1.,UV.y);
		float r = length(p);
		float spot = 1.-smoothstep(.34,.5,r);
		float shine = 1.-smoothstep(.08,.18,length(p-vec2(-.12,.1)));
		ALBEDO = mix(tint,vec3(1.,1.,.89),max(.47*spot,shine));
		ALPHA = strength*max(.95*spot,.74*(1.-smoothstep(.25,.96,r)));
	}
}
