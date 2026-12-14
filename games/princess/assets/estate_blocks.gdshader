shader_type spatial;
render_mode world_vertex_coords;
varying vec3 point;
varying vec3 axis;
varying float kind;

float speck(vec2 cell) {
	vec3 v = fract(vec3(cell.xyx) * vec3(.1381,.11369,.1277));
	v += dot(v,v.yzx+19.19);
	return fract((v.x+v.y)*v.z);
}

void vertex() {
	point = VERTEX;
	axis = abs(NORMAL);
	kind = UV.x;
}

void fragment() {
	vec2 p = axis.y > .5 ? point.xz : (axis.x > .5 ? point.zy : point.xy);
	vec2 f = fract(p);
	float grit = speck(floor(p*24.));
	float patch = speck(floor(p*7. + grit*.43));
	float grain = mix(.89,1.11,patch)*mix(.93,1.07,grit);
	float joint = max(abs(f.x-.5),abs(f.y-.5));
	float bevel = smoothstep(.455,.495,joint);
	vec3 color = vec3(.44,.236,.11);
	if (kind > .5 && kind < 3.5) {
		color = vec3(.28,.33,.39);
		float seam = abs(sin(19.*p.y + 3.*sin(p.x*5.) + patch*.78));
		color *= .83+.20*smoothstep(.05,.42,seam);
		if (kind > 1.5) {
			float mineral = smoothstep(.61,.78,speck(floor(p*5.))*.82+grit*.27);
			color = mix(color,kind < 2.5 ? vec3(.032,.045,.07) : vec3(.91,.48,.23),mineral);
			color += vec3(.17)*mineral*step(.87,grit);
		}
	} else if (kind > 3.5 && kind < 5.5) {
		vec2 wood = kind < 4.5 ? p.yx : p;
		float rings = sin(wood.y*88.+sin(8.*wood.x+wood.y*21.)*1.8+grit);
		color = kind < 4.5 ? vec3(.315,.134,.052) : vec3(.62,.343,.132);
		color *= .96+.11*rings;
		if (kind > 4.5) color *= .6+.4*smoothstep(.014,.061,fract(wood.y*4.));
		else if (axis.y>.5) color *= 1.2+.21*sin(length(f-.5)*64.+grit);
	} else if (kind > 5.5 && kind < 6.5) {
		vec2 brick = fract(vec2(p.x*2.+floor(p.y*3.)*.5,p.y*3.));
		vec2 rim = min(brick,1.-brick);
		color = mix(vec3(.49,.44,.38),vec3(.285,.36,.445),smoothstep(.027,.059,min(rim.x,rim.y)));
	} else if (kind > 6.5 && kind < 7.5) {
		color = mix(vec3(.12,.55,.64),vec3(.77,.97,1.),smoothstep(.48,.53,sin(12.*(p.x+p.y))));
		if (joint<.44 && speck(floor(FRAGCOORD.xy))>.29) discard;
	} else if (kind > 7.5) {
		color = mix(vec3(.26,.079,.017),vec3(1.,.64,.125),1.-bevel);
		EMISSION = color * 1.8;
	}
	ALBEDO = color * grain * (1. - .29*bevel);
	ROUGHNESS = kind > 6.5 ? .29 : .89;
}
