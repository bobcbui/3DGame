shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec3 launch;
uniform float travel;
varying float strength;
varying vec3 tint;

void vertex() {
	float strand = UV2.y;
	float t = clamp(travel,0.,1.);
	float charge = smoothstep(-.515,0.,travel);
	bool silk = UV2.x > 1.5;
	bool pearl = UV2.x < .5;
	float u = silk ? max(0.,t-.43*(1.-UV.x)) : t;
	float lift = 4.*u*(1.-u);
	vec3 side = length(launch.xz)<.001 ? vec3(1.,0.,0.) : normalize(vec3(-launch.z,0.,launch.x));
	vec3 pole = vec3(0.,1.,0.);
	float half_turn = step(.5,strand);
	vec3 pos = launch*(1.-u)+pole*(.08*u + lift*(min(1.66,.69+.155*length(launch))-.22*half_turn));
	pos += side*(1.-2.*half_turn)*lift*min(.98,.36+.12*length(launch));
	float a = TAU*strand*2. + travel*3.7 + u*2.8;
	vec3 ray = cos(a)*side+sin(a)*pole;
	tint = mix(vec3(.45,.096,.98),vec3(.054,.64,.95),half_turn);
	vec2 billboard = vec2(0.);
	if (silk) {
		float taper = UV.x*(1.-smoothstep(.83,1.,UV.x));
		pos += ray*lift*(.14-.095*UV.x)+UV.y*(side+ray*.57)*(.041*taper);
		strength = smoothstep(0.,.08,u)*smoothstep(0.,.49,UV.x)*.89;
	} else {
		float jitter = fract(strand*9.37);
		if (!pearl) {
			pos += ray*(.44*(1.-charge)+.106+(.11+.18*jitter)*lift);
			pos += launch*.12*jitter*lift;
		}
		float size = pearl ? (.055+.16*charge+.05*lift)*(1.-.24*half_turn) : (.032+.048*jitter);
		billboard = vec2(2.*UV.x-1.,UV.y)*size;
		strength = smoothstep(-.515,-.36,travel);
	}
	vec4 view = MODELVIEW_MATRIX*vec4(pos,1.);
	view.xy += billboard;
	POSITION = PROJECTION_MATRIX*view;
}
void fragment() {
	if (UV2.x>1.5) {
		ALBEDO = mix(vec3(.87,.92,1.),tint,smoothstep(.02,.65,abs(UV.y)));
		ALPHA = strength*(1.-.66*abs(UV.y));
	} else if (UV2.x<.5) {
		vec2 p = vec2(2.*UV.x-1.,UV.y);
		float r = length(p);
		// A lobed calyx opens around the warm seed. Keep the silhouette
		// irregular even when the grain is flying directly at the camera.
		float a = atan(p.y,p.x+.00001)+travel*2.6+UV2.y*PI;
		float petals = .5+.5*cos(5.*a+1.9*r);
		float edge = r-(.36+.35*petals+.08*sin(2.*a));
		float veins = smoothstep(.66,.97,petals)*smoothstep(.14,.42,r);
		float surface = 1.-smoothstep(-.06,.016,edge);
		float core = 1.-smoothstep(.135,.29,length(p-vec2(-.05,.024)));
		float glint = 1.-smoothstep(.027,.085,length(p-vec2(.13,.14)));
		vec3 light = mix(tint,vec3(.65,.85,1.),.73*veins+.27*smoothstep(-.18,.0,edge));
		ALBEDO = mix(light,vec3(1.,.93,.56),max(glint,core));
		ALPHA = strength*max(.95*surface,.48*(1.-smoothstep(.24,.96,r)));
	} else {
		vec2 p = abs(vec2(2.*UV.x-1.,UV.y));
		float r = length(p);
		float star = 1.-smoothstep(.85,1.,p.x+p.y+10.*p.x*p.y);
		float ball = 1.-smoothstep(.23,.46,r);
		float haze = 1.-smoothstep(.29,.98,r);
		ALBEDO = mix(tint,vec3(.98,1.,.87),max(star,ball));
		ALPHA = strength*max(star,max(ball,haze*.36));
	}
}
