shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
uniform float age = 0.;
varying float alpha;
varying vec3 color;
varying float phase;

void vertex() {
	float u = UV.x;
	float v = UV.y;
	float a = TAU*u;
	float s = UV2.y;
	vec3 sky = vec3(.78,1.,.97);
	if (UV2.x<.5) {
		// The water slips up the scutes, tightens around the crown
		// and tumbles with the shell over the final tenth of the windup.
		float t = clamp(age+1.,0.,1.);
		float coil = smoothstep(.03,.82,t);
		float pull = smoothstep(.82,1.,t);
		float theta = TAU*s+3.3*u+5.1*t+2.1*t*t;
		float taper = sin(PI*u);
		float r = mix(1.16,.18,.42*coil+.58*u)+.36*pull;
		float h = -.47+.85*u+.27*coil-.49*pull;
		float side = v-.5;
		r += .16*taper*side;
		VERTEX = vec3(cos(theta)*r,h+.09*side*taper,sin(theta)*r);
		alpha = smoothstep(0.,.16,t)*taper;
		color = mix(vec3(.032,.52,.77),sky,max(smoothstep(.52,.97,v),smoothstep(.53,1.,u)));
		phase = theta;
	} else {
		float seed = fract(sin(43.*u+1.73)*258.1);
		vec3 ray = vec3(cos(a),0.,sin(a))*s;
		vec3 side = vec3(-sin(a),0.,cos(a));
		float crest = .53+.24*sin(11.*a+1.4)+.17*cos(19.*a)+.06*sin(31.*a);
		if (UV2.x<1.5) {
			float t = clamp(age/.49,0.,1.);
			float burst = 1.-pow(1.-clamp(t*3.,0.,1.),3.);
			float rim = (.19+.53*crest)*burst*(1.-.81*t);
			VERTEX.y += .04+v*rim;
			VERTEX += ray*(.32*t+(.22*burst-.08)*v);
			VERTEX += side*(v*crest*(.05+.15*t));
			alpha = (1.-smoothstep(.27,1.,t))*(.36+.51*crest);
			color = mix(vec3(.023,.31,.61),vec3(.034,.83,.86),v);
			phase = crest+.27*sin(a*37.+t*4.);
		} else {
			float t = clamp((age-seed*.055)/(.38+.27*seed),0.,1.);
			float drift = .5+seed*.5;
			vec3 axis = normalize(vec3(0.,1.33-2.55*t,0.)+ray*.35+side*(seed-.5)*.75);
			VERTEX += ray*(drift*.57*t+.05)+side*(seed-.5)*.76*t;
			VERTEX.y += .09+4.*t*(1.-t)*(.41+.62*drift);
			float size = (.045+.103*seed)*(1.-.58*t);
			VERTEX += size*(axis*cos(v*PI*.5)+side*.42*sin(v*PI*.5));
			alpha = smoothstep(.0,.095,t)*(1.-smoothstep(.71,1.,t));
			color = mix(vec3(.065,.68,.92),sky,.5+.5*cos(v*PI*.5));
			phase = seed;
		}
	}
}

void fragment() {
	if (UV2.x>.5 && UV2.x<1.5) {
		float edge = .75+.16*phase+.051*sin(48.*UV.x*TAU+UV.y*6.);
		float cap = smoothstep(edge-.036,edge+.032,UV.y);
		ALBEDO = mix(color,vec3(.87,1.,.98),cap);
		ALPHA = alpha*(.66+.34*cap);
	} else {
		ALBEDO = color;
		ALPHA = alpha;
	}
}
