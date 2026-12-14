shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;

uniform float age = 0.;
uniform vec3 hero;
varying float intensity;
varying float side_tint;
varying float light_pass;

void vertex(){
	float phase = INSTANCE_CUSTOM.z;
	float dt = age - INSTANCE_CUSTOM.x;
	float size = INSTANCE_CUSTOM.y;
	float bloom = INSTANCE_CUSTOM.w;
	float thaw = 0.76 + 0.22*phase + 0.19*bloom;
	vec3 p = VERTEX;
	light_pass = 0.;
	side_tint = phase;
	if (UV.x < 0.5) {
		float rise = clamp(dt/.21,0.,1.);
		float retreat = smoothstep(thaw, thaw+.42,dt);
		float height = rise*(2.-rise)*(1.-retreat);
		p.xz *= size*(.58+.42*height);
		p.y = p.y*height*size-.16*(1.-height);
		intensity = smoothstep(0.,.065,dt)*(1.-retreat);
		light_pass = (1.-smoothstep(.0,.12,abs(p.y-(dt-.14)*2.45)))*.25;
		light_pass += .24*retreat;
	} else if (UV.x < 1.5) {
		float u = clamp(dt/.69,0.,1.);
		p.xz *= (.13 + u*(2.-u))*(.83+.42*bloom);
		p.y += .14+.11*u;
		intensity = smoothstep(.0,.075,dt)*(1.-smoothstep(.14,.69,dt));
	} else {
		float seed = UV2.y;
		float onset = (seed < .5 ? .035 : thaw) + .10*seed;
		float u = clamp((dt-onset)/.54,0.,1.);
		float angle = phase*6.283185 + seed*17. + u*1.1;
		vec2 axis = vec2(cos(angle),sin(angle));
		float spin = seed*13.+u*3.;
		p.xy = mat2(vec2(cos(spin),sin(spin)),vec2(-sin(spin),cos(spin)))*p.xy;
		p.xz += axis*(.14+u*(.59+phase*.5));
		p.y += size*(.23+u*(1.-u)*(4.+seed*2.6));
		intensity = smoothstep(.0,.14,u)*(1.-smoothstep(.46,1.,u));
	}
	// Follow the ground at the base without bending airborne facets uphill.
	float grade = dot(p.xz, vec2(MODEL_MATRIX[0].y,MODEL_MATRIX[2].y));
	if (UV.x < .5) {
		p.y -= grade*smoothstep(.0,.55,p.y);
	} else if (UV.x >= 1.5) {
		p.y -= grade;
	}
	// Fade in front of the player's body, keeping the ground silhouette.
	vec3 eye = (VIEW_MATRIX * vec4(hero,1.)).xyz;
	vec3 v = (MODELVIEW_MATRIX * vec4(p,1.)).xyz;
	vec2 delta = v.xy - eye.xy * (v.z / min(-.1,eye.z));
	float clear = smoothstep(.25,.66,length(delta*vec2(1.,.46)));
	intensity *= mix(.12,1.,max(clear,smoothstep(.0,.64,eye.z-v.z)));
	VERTEX = p;
}

void fragment(){
	float value = UV.y+light_pass;
	vec3 shade = mix(vec3(.069,.21,.53),vec3(.22,.16,.53),side_tint);
	vec3 tint = mix(shade,vec3(.16,.67,.92),smoothstep(.04,.42,value));
	tint = mix(tint,vec3(.26,.88,1.),smoothstep(.45,.61,value));
	ALBEDO = mix(tint,vec3(.94,1.,1.),smoothstep(.64,.93,value));
	ALPHA = intensity*UV2.x*.86;
}
