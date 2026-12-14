shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float age = 0.;
uniform float release_at;
uniform vec3 heading;
varying vec3 tint;
varying float strength;

void vertex() {
	float phase = UV2.y;
	float n = fract(phase*12.37);
	bool stream = UV2.x<.5;
	bool star = UV2.x>1.5;
	float dt = age-release_at;
	float charge = smoothstep(-release_at,0.,dt);
	float delay = stream ? .235*(1.-UV.x) : (star ? 0. : .29*n);
	float t = clamp((dt-delay)/.255,0.,1.);
	float sway = TAU*phase + age*9. + (stream ? 2.6*UV.x : 0.) + t*2.;
	float spread = mix(.36,.082,charge) + .39*sin(PI*t);
	vec3 up = vec3(0.,1.,0.);
	vec3 radial = vec3(cos(sway),0.,sin(sway));
	vec3 p = up*(t*(2.03+2.9*t)) + heading*(1.96*t*t);
	vec2 sprite = vec2(0.);
	tint = mix(vec3(.36,.25,1.),vec3(.96,.52,1.),n);
	if (stream) {
		float width = (.012+.037*UV.x)*sin(PI*(.02+.91*UV.x));
		p += radial*(spread+width*UV.y);
		p.y += (.44+.35*(1.-charge))*(UV.x-1.) + width*UV.y;
		strength = charge*(1.-smoothstep(.48,1.,t))*smoothstep(.0,.39,UV.x);
	} else if (star) {
		sprite = vec2(2.*UV.x-1.,UV.y)*(.115+.225*charge+.098*sin(PI*t));
		strength = smoothstep(-release_at,-.085,dt)*(1.-smoothstep(.56,.99,t));
	} else {
		p += radial*(spread*(.45+.9*n)+.47*n*smoothstep(0.,.32,dt));
		p.y += (.16-.81*n)*(1.-charge)+(.55-.94*n)*sin(PI*t);
		sprite = vec2(2.*UV.x-1.,UV.y)*(.032+.115*n);
		strength = smoothstep(-release_at,-.054,dt)*(1.-smoothstep(.32,1.,t));
	}
	vec4 v = MODELVIEW_MATRIX*vec4(p,1.);
	v.xy += sprite;
	POSITION = PROJECTION_MATRIX*v;
}

void fragment() {
	if (UV2.x<.5) {
		ALBEDO = mix(vec3(1.,.96,.96),tint,smoothstep(.0,.92,abs(UV.y)));
		ALPHA = strength*(.92-.77*abs(UV.y));
	} else {
		vec2 q = vec2(UV.x*2.-1.,UV.y);
		float angle = .52 + age*2.3 + UV2.y*TAU;
		vec2 p = abs(mat2(vec2(cos(angle),sin(angle)),vec2(-sin(angle),cos(angle)))*q);
		float r = length(p);
		bool star = UV2.x>1.5;
		float shine = 1.-smoothstep(.68,.99,p.x+.94*p.y+7.*p.x*p.y);
		float core = 1.-smoothstep(.09,.32,r);
		float halo = 1.-smoothstep(.12,.97,r);
		vec3 centre = star ? vec3(1.,.9,.43) : vec3(.88,.86,1.);
		ALBEDO = mix(mix(tint,centre,shine),vec3(1.,1.,.95),core);
		ALPHA = strength*max(shine,halo*(star?.74:.44));
	}
}
