shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;

// UV2.x is the height of this plume, UV2.y selects flame, spark or ground.
// All geometry is batched. Only the clock and hero's position change in flight.
uniform float age = 0.0;
uniform float duration = 3.0;
uniform vec3 hero = vec3(0.0);
uniform bool field_cast = false;
uniform vec4 heart : source_color = vec4(1.0, .965, .68, 1.0);
uniform vec4 honey : source_color = vec4(1.0, .72, .12, 1.0);
uniform vec4 coral : source_color = vec4(1.0, .29, .075, 1.0);
uniform vec4 ash : source_color = vec4(.72, .095, .065, 1.0);
varying float energy;

void vertex() {
	float h = UV2.x;
	float phase = UV.y;
	float t = max(age, 0.0);
	float out_phase = smoothstep(duration - .64, duration + .22, t);
	energy = smoothstep(0., .075, t) * (1. - out_phase);
	if (UV2.y < .5) {
		float y = UV.x;
		// The base is planted. Each tongue draws a tapering S as its crest
		// rises, then curls in a shared breeze just before it disappears.
		float cycle = t*(1.15 + .26*sin(phase*3.4)) + phase*1.76;
		float wave = cycle*6.283185 - y*5.4;
		float rise = smoothstep(0., .16, t) * (1. - out_phase * .83);
		float flare = .22 * exp(-5. * fract(t));
		float stretch = rise * (.86 + .19*sin(cycle*6.283185) + .09*cos(phase + 11.*t) + flare);
		vec2 lean = vec2(cos(phase*.93),sin(phase*.93));
		vec2 wind = vec2(.16+.065*sin(t*3.),.06*cos(t*3.));
		VERTEX.y += h * y * (stretch - 1.);
		VERTEX.xz += h * y * rise * (wind*y + lean*(.23*sin(wave)+.064*sin(wave*1.67)));
		energy *= 1.-smoothstep(.72,1.,y)*(.28-.22*cos(wave));
	} else if (UV2.y < 1.5) {
		float life = fract(phase + t*(.61+.16*sin(phase*34.)));
		float a = phase*137.4 + life*2.6;
		VERTEX.y += h * life * (1.52-.48*life);
		VERTEX.xz += h * life * vec2(.16*sin(a)+.12*life,.19*cos(a));
		energy *= smoothstep(.0,.16,life)*(1.-smoothstep(.65,1.,life));
	}
	if (field_cast && UV2.y < 1.5 && h > .45) {
		vec3 eye = (VIEW_MATRIX * vec4(hero,1.)).xyz;
		vec3 v = (MODELVIEW_MATRIX * vec4(VERTEX,1.)).xyz;
		vec2 offset = v.xy - eye.xy * (v.z/min(-.1,eye.z));
		float clear = smoothstep(.23,.69,length(offset*vec2(1.,.45)));
		energy *= mix(.18,1.,max(clear,smoothstep(0.,.56,eye.z-v.z)));
	}
}

void fragment() {
	float t = max(age, 0.0);
	vec3 tint;
	float opacity = energy;
	if (UV2.y < .5) {
		float y = UV.x;
		float edge = 1.0-abs(dot(normalize(NORMAL),VIEW));
		float curl = t*9.6+UV.y-y*7.4;
		float streak = sin(5.5*NORMAL.x+curl)*.11+.065*cos(12.*NORMAL.z-curl*.67);
		float heat = 1.02-y+streak-.31*edge;
		tint = mix(ash.rgb,coral.rgb,smoothstep(-.12,.13,heat));
		tint = mix(tint,honey.rgb,smoothstep(.29,.39,heat));
		tint = mix(tint,heart.rgb,smoothstep(.68,.76,heat));
		opacity *= (.93-.51*smoothstep(.55,1.,y))*(.64+.36*smoothstep(0.,.16,y));
	} else if (UV2.y < 1.5) {
		tint = mix(coral.rgb,heart.rgb,energy);
	} else {
		// Concentric broken strokes travel out from the impact between pulses.
		float r=length(UV);
		if (r>=1.) discard;
		float a=atan(UV.y,UV.x+.0001);
		float front=fract(t);
		float wave=1.-smoothstep(.0,.046,abs(r-front));
		float ring=1.-smoothstep(.009,.024,abs(r-.92));
		float strokes=smoothstep(-.30,.08,sin(8.*a-t*1.65));
		float glow=clamp(wave*(1.-front)+ring*strokes,0.,1.);
		tint=mix(coral.rgb,heart.rgb,glow);
		opacity *= (.17+.12*(1.-r)+glow*.62)*(1.-smoothstep(.94,1.,r));
	}
	ALBEDO = tint;
	ALPHA = opacity;
}
