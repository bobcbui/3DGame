shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled, unshaded;

uniform sampler2D northern_survey : filter_linear, repeat_disable;
uniform sampler2D horizon_paint : source_color, filter_linear_mipmap, repeat_disable;
uniform vec2 survey_origin;
uniform vec2 survey_span;
varying vec2 water_position;

void vertex() {
	water_position = VERTEX.xz;
}

void fragment() {
	vec2 p = water_position;
	float depth = COLOR.r;
	float sea = COLOR.g;
	float pool = 0.0;
	if (p.y < -80.0) {
		vec2 uv = (p - survey_origin) / survey_span;
		vec2 code = texture(northern_survey, uv).rg * 255.0;
		float bed = code.r + code.g / 256.0 - 8.0;
		// Fade the last seabed samples to deep water beyond the survey. The
		// clamped texture would otherwise extend the last shoal to the horizon.
		vec2 outside = max(-uv,uv-vec2(1.0))*survey_span;
		float mapped = 1.0 - smoothstep(0.0,3.0,max(outside.x,outside.y));
		depth = min(depth,mix(1.0,clamp((-2.1-bed)/2.7,0.0,1.0),mapped));
		pool = 1.0 - smoothstep(1.0, 1.27, length((p - vec2(8.0, -177.0)) / vec2(23.0, 19.0)));
		sea *= 1.0 - pool;
	}
	// Cross two wave trains at different speeds. Their intersections draw the
	// fine moving light on the riverbed, while long crests read from the bank.
	float tide = sin(dot(p,vec2(.64,.34)) + TIME*.88 + .49*sin(.48*p.y));
	float swell = sin(dot(p,vec2(-.29,1.36)) - TIME*1.16 + .56*sin(.31*p.x));
	float flick = sin(dot(p,vec2(1.63,3.26)) + tide*.84 + TIME*1.07);
	vec3 n = normalize(vec3(.050*tide+.018*flick,1.0,.056*swell-.012*flick));
	vec3 view_world = normalize(mat3(INV_VIEW_MATRIX)*VIEW);
	vec3 ray = reflect(-view_world,n);
	float u = abs(fract(atan(ray.x,ray.z)/TAU+.42)*2.0-1.0);
	float v = clamp(.765-asin(clamp(ray.y,-1.0,1.0))*1.10,.002,.998);
	vec3 reflection = texture(horizon_paint,vec2(u,v)).rgb;
	float fresnel = pow(1.0-clamp(dot(n,view_world),0.0,1.0),2.5);
	float shoal = 1.0-smoothstep(.10,.78,depth);
	float net = 1.0-smoothstep(.018,.19,abs(sin(2.6*p.x+swell+TIME*.42)
			+ .88*sin(2.2*p.y+tide-TIME*.35)));
	float crest = smoothstep(.74,.94,swell*.49+tide*.36+flick*.15);
	float wash_line = 1.0-smoothstep(.014,.058,abs(depth-.075-.023*tide));
	float foam = wash_line * smoothstep(-.54,.58,swell+.37*flick);
	vec3 shelf = mix(vec3(.18,.62,.46),vec3(.18,.64,.58),sea);
	vec3 deep = mix(vec3(.047,.33,.36),vec3(.054,.29,.49),sea);
	vec3 water = mix(shelf,deep,smoothstep(.025,.87,depth));
	water += vec3(.13,.18,.10)*net*shoal;
	// A sheltered pool reflects a narrow opening in the cirque. Keep the
	// sky diffuse here, so shallow stones remain visible at a grazing angle.
	reflection = mix(reflection, vec3(.31,.59,.60), .45*pool);
	water = mix(water,reflection,.06+mix(.44,.22,pool)*fresnel);
	ALBEDO = mix(water,vec3(.77,.93,.85),crest*(.16+.18*fresnel)+foam*.49);
	ALPHA = mix(.28,.93+.06*sea,smoothstep(.01,.92,depth)) + .10*foam;
	// Blend the distant sea into the painted horizon before the far clipping plane.
	float distance_to_eye = length(INV_VIEW_MATRIX[3].xz - p);
	float dip = asin(clamp(view_world.y,0.0,1.0));
	vec3 sea_haze = mix(vec3(.31,.52,.65),vec3(.34,.51,.61),smoothstep(.26,.72,dip));
	ALBEDO = mix(ALBEDO,sea_haze,sea*smoothstep(170.0,380.0,distance_to_eye));
	ALPHA *= 1.0 - sea * smoothstep(250.0, 435.0, distance_to_eye);
}
