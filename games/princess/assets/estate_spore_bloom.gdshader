shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float age;
varying float strength;
varying vec3 tint;
void vertex() {
	float seed = UV2.y;
	float u = UV.x;
	float edge = UV.y;
	vec3 pos;
	vec2 billboard = vec2(0.);
	vec3 ray = normalize(vec3(-VERTEX.z,0.,VERTEX.x));
	if (UV2.x<.5) {
		float inner = step(.4,fract(seed*6.+.01));
		float t = clamp((age-.032*inner)/(.39+.093*inner),0.,1.);
		float spread = 1.-pow(1.-t,3.);
		float bend = sin(PI*u);
		pos = VERTEX*(.18+.82*spread)*u;
		pos.y += .1+(.23+.36*inner+.42*spread)*bend+.51*u*(1.-spread);
		pos += ray*bend*(.16*u+.14*edge)*(.42+.58*spread);
		strength = smoothstep(u-.4,u+.05,spread*1.8)*(1.-smoothstep(.34+.33*u,1.,t));
		tint = mix(vec3(.39,.089,.91),vec3(.068,.64,.91),inner);
	} else {
		float j = fract(seed*39.8);
		float t = clamp((age-.071*j)/(.43+.28*j),0.,1.);
		pos = VERTEX*(1.-.79*(1.-t)*(1.-t));
		pos.y += .12+(.43+.85*j)*t*(3.21-2.97*t);
		pos += ray*(sin(t*5.1+seed*2.)*.13*t);
		billboard = vec2(2.*u-1.,edge)*(.045+.076*j)*(1.-.47*t);
		strength = smoothstep(0.,.09,t)*(1.-smoothstep(.55,1.,t));
		tint = mix(vec3(.68,.36,1.),vec3(.29,.88,1.),step(.48,j));
	}
	vec4 view = MODELVIEW_MATRIX*vec4(pos,1.);
	view.xy += billboard;
	POSITION = PROJECTION_MATRIX*view;
}
void fragment() {
	if (UV2.x<.5) {
		float rim = smoothstep(.65,.92,abs(UV.y));
		float vein = 1.-smoothstep(.02,.15,abs(UV.y));
		ALBEDO = mix(tint,vec3(.88,.95,1.),.67*rim+.44*vein);
		ALPHA = strength*(.39+.48*rim+.23*vein);
	} else {
		vec2 p = abs(vec2(2.*UV.x-1.,UV.y));
		float star = 1.-smoothstep(.55,1.,p.x+p.y+6.*p.x*p.y);
		ALBEDO = mix(tint,vec3(1.,1.,.83),star);
		ALPHA = strength*max(star,.64*(1.-smoothstep(.19,.91,length(p))));
	}
}
