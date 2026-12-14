shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec3 launch;
uniform float travel;
varying float strength;
varying vec3 tint;

void vertex() {
	float t = clamp(travel,0.,1.);
	float coil = smoothstep(-.72,0.,travel);
	float seed = UV2.y;
	float noise = fract(seed*13.39);
	bool trail = UV2.x>1.5;
	bool heart = UV2.x<.5;
	float lag = trail ? .39*(1.-UV.x) : (heart ? 0. : .31*noise);
	float u = max(0.,t-lag);
	float lift = 4.*u*(1.-u);
	vec3 up = vec3(0.,1.,0.);
	vec3 side = length(launch.xz)<.01 ? vec3(1.,0.,0.) : normalize(vec3(launch.z,0.,-launch.x));
	vec3 p = launch*(1.-u);
	// The whole plume follows a single ballistic arc, including the tail.
	p.y += .07*u + lift*min(1.92,1.06+.12*length(launch));
	p += side*lift*min(.84,.12*length(launch));
	float a = TAU*seed+travel*4.3+u*5.;
	vec3 spiral = side*cos(a) + up*sin(a);
	vec2 quad = vec2(0.);
	tint = mix(vec3(1.,.11,.065),vec3(1.,.7,.12),noise);
	if (trail) {
		float width = (.023+.035*UV.x)*smoothstep(0.,.38,UV.x);
		p += spiral*lift*(.19-.111*UV.x) + UV.y*width*(side+.63*spiral);
		strength = smoothstep(0.,.11,u)*smoothstep(0.,.87,UV.x);
	} else {
		if (!heart) {
			vec3 orbit = vec3(cos(a),.44*noise,sin(a));
			p += mix(orbit*(.47-.36*coil),spiral*(.1+.27*noise),smoothstep(.0,.22,t));
			p.y -= (1.-coil)*.24;
		}
		float extent = heart ? .05+.18*coil+.072*lift : .03+.071*noise;
		quad = vec2(2.*UV.x-1.,UV.y)*extent;
		strength = smoothstep(-.72,-.50,travel);
	}
	vec4 view = MODELVIEW_MATRIX*vec4(p,1.);
	view.xy += quad;
	POSITION = PROJECTION_MATRIX*view;
}

void fragment() {
	vec2 p = vec2(2.*UV.x-1.,UV.y);
	float r = length(p);
	if (UV2.x>1.5) {
		ALBEDO = mix(vec3(1.,.94,.54),tint,abs(p.y));
		ALPHA = strength*(.93-.8*abs(p.y));
	} else if (UV2.x<.5) {
		// Fluted amber seed case, with a hot core and a crisp red skirt.
		float a = atan(p.y,p.x+.0001)+travel*3.;
		float vein = .5+.5*cos(7.*a+r*1.6);
		float d = r-.54-.13*vein;
		float rim = 1.-smoothstep(.0,.06,d);
		vec3 skin = mix(vec3(1.,.13,.046),vec3(1.,.77,.2),.77*vein);
		float core = 1.-smoothstep(.20,.39,r+.062*cos(5.*a));
		ALBEDO = mix(skin,vec3(1.,.99,.74),max(core,1.-smoothstep(.0,.05,abs(d+.04))));
		ALPHA = strength*max(.97*rim,.49*(1.-smoothstep(.38,1.,r)));
	} else {
		float bead = 1.-smoothstep(.29,.49,r);
		ALBEDO = mix(tint,vec3(1.,1.,.68),bead);
		ALPHA = strength*max(bead,.66*(1.-smoothstep(.25,.97,r)));
	}
}
