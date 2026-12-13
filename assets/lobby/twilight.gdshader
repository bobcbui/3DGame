shader_type canvas_item;
render_mode unshaded;
uniform bool platform = false;
uniform vec2 base = vec2(.205, .794);
uniform vec2 extent = vec2(1.);
varying vec2 local;

void vertex() {
	local = VERTEX / max(vec2(1.), extent);
}

void fragment() {
	// Soften the room while keeping the avatar and cover art in focus.
	vec2 d = 4.0 / extent;
	vec3 room = texture(TEXTURE, UV).rgb * .16;
	for(int i=0;i<8;i++){
		float phase = float(i)*2.399;
		room += texture(TEXTURE,UV+d*vec2(cos(phase),sin(phase))*sqrt(float(i)+1.)).rgb*.105;
	}
	float luma = dot(room,vec3(.24,.67,.09));
	float glow = exp(-dot((local-vec2(.205,.42))*vec2(3.6,1.65),(local-vec2(.205,.42))*vec2(3.6,1.65)));
	vec3 dusk = mix(vec3(.046,.067,.17),vec3(.278,.32,.64),glow);
	dusk += vec3(.22,.21,.365)*(luma-.38) + room*vec3(.086,.066,.12);
	dusk += vec3(.01,.12,.15) * glow * (1.-local.x);
	dusk = mix(dusk,vec3(.04,.063,.135),smoothstep(.71,1.,local.y)*.75);
	if (platform) {
		vec2 p = (local-base) / vec2(.139,.040);
		float r = length(p);
		float halo = exp(-abs(r-1.)*5.);
		float band = 1. - smoothstep(.007,.037,abs(r-1.));
		dusk += vec3(.19,.25,.55) * (halo*.7 + band*.8 + .32*(1.-smoothstep(.88,1.,r)));
		dusk *= 1.-.6 * exp(-dot(p,p)*9.);
	}
	COLOR = vec4(dusk,1.);
}
