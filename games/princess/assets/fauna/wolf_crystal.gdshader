shader_type spatial;
render_mode cull_back;

// The six facets and the root-to-tip coordinate are authored with the coat.
varying float along_back;

void vertex() {
	along_back = VERTEX.z;
}

void fragment() {
	float u = UV.x;
	float face = UV.y * 6.;
	float bevel = abs(fract(face + .5) - .5);
	float edge = .5 * fwidth(face);
	float line = (1. - smoothstep(.006, .028 + edge, bevel)) * (1. - smoothstep(.07,.28,edge));
	float crest = smoothstep(.43,.97,u);
	float facet = abs(fract(face)-.5);
	float break_at = .73 - facet * .21;
	float ice = smoothstep(break_at-.012, break_at+.012, u);
	float lift = max(0.,dot(NORMAL,VIEW));
	float glint = max(0.,cos(along_back*3.6 + 2.1*u + TIME*1.6));
	glint *= glint;
	glint *= glint;
	glint *= glint;
	vec3 prism = COLOR.rgb * mix(.77,1.12,ice);
	vec3 sky = vec3(.20,.67,.88);
	prism += sky * (line*.27 + ice*.088);
	ALBEDO = prism;
	EMISSION = prism*(.22 + .18*crest) + sky*crest*(.10*glint + .22*line + .12*(1.-lift));
	ROUGHNESS = .44;
	SPECULAR = .26;
}

void light() {
	float nl = dot(NORMAL,LIGHT);
	vec3 shade = mix(vec3(.17,.22,.36),vec3(.63,.71,.79),smoothstep(-.22,.08,nl));
	shade = mix(shade,vec3(.84,.94,1.),smoothstep(.39,.48,nl));
	float gleam = smoothstep(.962,.992,dot(NORMAL,normalize(LIGHT+VIEW)));
	DIFFUSE_LIGHT += shade * LIGHT_COLOR * ATTENUATION / PI;
	SPECULAR_LIGHT += gleam * vec3(.07,.11,.14) * LIGHT_COLOR * ATTENUATION;
}
