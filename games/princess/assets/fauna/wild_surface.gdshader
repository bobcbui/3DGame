shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Growth coordinates are attached to each sculpted part. U runs along its
// spine, V wraps around it. Band 2 is reserved for individual feather vanes.
uniform int finish = 0;
const int FUR = 0;
const int SHELL = 1;
const int SCALES = 2;
const int PLUMAGE = 3;
const int BARK = 4;
const int HORN = 5;
const int EYE = 6;
const int CRYSTAL = 7;
const int HIDE = 8;
const int CROWN = 9;
const int CARAPACE = 10;

float fade_fine(float frequency) {
	return 1. - smoothstep(.18, .54, fwidth(frequency));
}

float hash21(vec2 p) {
	vec3 k = fract(p.xyx * vec3(.1031,.11369,.13787));
	k += dot(k,k.yzx+19.19);
	return fract((k.x + k.y)*k.z);
}

// Periodic laterally so the join on the underside does not cut a stripe.
float grain(vec2 p, float period) {
	vec2 f = smoothstep(vec2(0.),vec2(1.),fract(p));
	vec2 q = floor(p);
	vec2 y = mod(q.yy+vec2(0.,1.),period);
	return mix(mix(hash21(vec2(q.x,y.x)),hash21(vec2(q.x+1.,y.x)),f.x),
	           mix(hash21(vec2(q.x,y.y)),hash21(vec2(q.x+1.,y.y)),f.x), f.y)-.5;
}

void fragment() {
	vec3 paint = COLOR.rgb;
	float u = UV.x;
	float v = UV.y;
	float a = TAU * v;
	float sheen = 1.-clamp(dot(NORMAL, VIEW),0.,1.);
	float grazing = sheen*sheen*sheen;
	// Break up broad colour blocks with low-frequency pigment mottling.
	float patch = sin(a*5. + sin(u*15.))*cos(u*17.) * fade_fine(v*5.);
	float rough = .69;
	float spec = .27;
	float rim = .095;
	float metal = 0.;
	vec3 glow = vec3(0.);
	// Keep the artist's light markings and dark leather away from clipping.
	float luma = dot(paint, vec3(.23,.65,.12));
	vec3 coat = mix(paint,vec3(luma),.082)*.805 + sqrt(max(vec3(.0),paint))*.20 + vec3(.022,.027,.044);
	coat *= 1. + .043*patch;
	if (finish == EYE) {
		coat = paint*.84 + vec3(.004,.006,.014);
		spec = .48;
		rough = .235;
		rim = .01;
		glow = vec3(.04,.10,.15)*grazing + .24*paint;
	} else if (finish == CRYSTAL) {
		coat = mix(paint,vec3(.56,.82,.96),.21*grazing);
		glow = coat*(.15+.33*grazing);
		rough = .25;
		metal = .31;
		spec = .54;
	} else if (finish == CROWN) {
		// Leaf inlays and tine tips catch the sky even against a dark canopy.
		float up = (INV_VIEW_MATRIX * vec4(NORMAL,0.)).y;
		float sky = smoothstep(-.24,.49,up);
		vec3 reflected = sqrt(max(paint,vec3(0.)));
		coat *= .80;
		glow = reflected*(.21+.19*sky) + vec3(.11,.18,.24)*grazing;
		rough = .54;
		spec = .3;
	} else if (finish == HORN) {
		float rings = u*23.+.39*sin(a*3.+u*9.);
		float growth = cos(TAU*rings)*fade_fine(rings);
		coat *= .92 + u*.17 + .055*growth;
		rough = .50-.054*growth;
		spec = .34;
	} else if (finish == PLUMAGE && u > 1.5) {
		// Continuous shaft on either side of a vane, with paired diagonal barbs.
		float across = abs(cos(a));
		float shaft = 1.-smoothstep(.012, .088+fwidth(across), across);
		float barbs = u*44. - across*7.;
		float barb = sin(TAU*barbs)*fade_fine(barbs);
		coat *= .85 + .24 * shaft + .18 * across + .092 * barb;
		coat += vec3(.065,.048,.034)*shaft;
		rough = .59 - .085*barb;
		rim = .18;
	} else if (finish == CARAPACE) {
		// The broad scutes are sculpted. Let their painted margins
		// catch skylight without stamping a second set of scales on top.
		float wash = cos(a*4.+u*8.)*fade_fine(4.*v);
		coat *= 1.+.045*wash;
		rough = .84-.034*wash;
		rim = .063;
		spec = .20;
	} else if (finish == SCALES) {
		// Overlapping rows. Resolve the lobed edge only when it spans pixels.
		float density = u>3.5 ? 42. : 14.;
		vec2 grid = vec2(density*u, 13.*v);
		float filter_size = max(fwidth(grid.x),fwidth(grid.y));
		float scale_fade = 1.-smoothstep(.26,.77,filter_size);
		// Offset adjoining courses, blending through the intersection of
		// each pair so the outline continues through the row change.
		float row = floor(grid.x);
		float t = fract(grid.y+row*.5)-.5;
		float g = fract(grid.x);
		float edge0 = g - 1.23 + 1.46*t*t;
		float edge1 = g - .23 + 1.46*pow(.5-abs(t),2.);
		float edge = abs(edge0)<abs(edge1) ? edge0 : edge1;
		float width = max(.054,.54*filter_size);
		float lip = 1.-smoothstep(0.,width,abs(edge+.036));
		float shadow = 1.-smoothstep(0.,width+.068,abs(edge-.058));
		coat *= 1.+(.09*lip-.225*shadow+.058*cos(TAU*(g-.4)))*scale_fade;
		coat += vec3(.016,.046,.045)*lip*scale_fade;
		rough = .55 - .074*lip*scale_fade;
		spec = .36;
	} else if (finish == SHELL || finish == HIDE) {
		float mottle = grain(vec2(9.*u,12.*v),12.)*fade_fine(12.*v);
		float pits = grain(vec2(44.*u,68.*v),68.)*fade_fine(68.*v);
		coat *= 1.+.19*mottle+.12*pits;
		if (finish == SHELL) {
			coat += vec3(.018,.065,.089)*grazing;
			rough = .46+.13*mottle;
			metal = .105;
			spec = .40;
		} else {
			rough = .58+.115*mottle;
		}
	} else {
		// Follow the growth of each lock, keeping the silhouette clean at distance.
		float flow = a*12. + 1.7*sin(a*4.+u*7.);
		float lobe = smoothstep(.18,.90,cos(flow))*fade_fine(v*12.);
		float stroke = sin(a*41.+2.*sin(flow)+u*14.)*fade_fine(v*41.);
		float wash = lobe*smoothstep(.24,.44,cos(u*18.-flow*.21));
		coat *= .985 + .072*lobe + .037*stroke + .104*wash;
		rough = .84-.055*lobe;
		rim = finish == BARK ? .04 : .19;
		spec = .20;
	}
	// A thin silhouette band and sky bounce preserve detail in back lighting.
	coat *= mix(1., .65, smoothstep(.63,.93,sheen));
	glow += coat*vec3(.10,.116,.167) + rim*vec3(.10,.156,.215)*grazing;
	ALBEDO = coat;
	EMISSION = glow;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = spec;

}

void light() {
	float nl = dot(NORMAL,LIGHT);
	float lower = smoothstep(-.18,.015,nl);
	float upper = smoothstep(.27,.47,nl);
	vec3 tone = mix(vec3(.105,.145,.225),vec3(.48,.52,.58),lower);
	tone = mix(tone,vec3(.84,.88,.96)*(.89+.11*nl),upper);
	DIFFUSE_LIGHT += tone * LIGHT_COLOR * ATTENUATION / PI;
	float nh = max(0.,dot(NORMAL,normalize(LIGHT+VIEW)));
	float glint = smoothstep(.944,.986,nh);
	float sharp = smoothstep(.984,.998,nh);
	SPECULAR_LIGHT += (glint*.165+sharp*.35)*(1.-ROUGHNESS)*(1.-ROUGHNESS)
			* LIGHT_COLOR * ATTENUATION * lower;
}
