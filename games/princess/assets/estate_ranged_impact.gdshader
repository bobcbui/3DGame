shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
uniform vec4 tint : source_color;
uniform float age = 0.;
uniform float force = 1.;
uniform bool arrow = true;
varying float opacity;
varying float gleam;

mat2 turn(float a) {
	return mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
}

void vertex() {
	vec3 ray = VERTEX;
	float u = UV.x;
	float seed = UV2.y;
	float spread = smoothstep(.0,.13,age);
	float width = 0.;
	vec3 tangent = vec3(0.);
	float shape = sin(PI*u);
	vec3 pos;
	if (UV2.x < .5) {
		// A pair of fletching curls on a bow hit. The staff instead leaves
		// two broken arcs turning in opposite directions around the bloom.
		float t = min(1.,age/(arrow ? .27 : .36));
		float r = mix(.075,arrow ? .45 : .54,spread);
		float a = arrow ? (-.48 + u * 1.89 + t*.9) : (.12 + u*2.64 + t*1.49);
		vec2 around = turn(a)*ray.xy;
		pos = vec3(around*r*(arrow ? mix(.6,1.32,u) : 1.),(.4-u)*(.34+.21*spread));
		tangent = vec3(-around.y,around.x,-.17);
		width = (.015+.027*(1.-t))*shape;
		opacity = (1.-smoothstep(.42,1.,t))*.94;
		gleam = .58;
	} else if (UV2.x < 1.5) {
		// Six facets grow along the local impact plane, then split at the tips.
		float t = min(1.,age/(arrow ? .21 : .34));
		vec2 d = turn(arrow ? .51+seed*.65 : .21+.43*t)*ray.xy;
		float size = arrow ? (.46+.31*seed) : (.51+.16*seed);
		float l = (.23+.77*spread)*size;
		float along = mix(.04+.56*t*t,1.,u);
		float bend = arrow ? .21*u*u : .075*shape;
		tangent = vec3(d,ray.z+.14);
		pos = tangent*along*l;
		pos.xy += vec2(-d.y,d.x)*bend;
		pos.z += .26*t;
		width = (arrow ? .056 : .092)*(1.-.67*t)*max(0.,1.-abs(u*2.-.81));
		opacity = 1.-smoothstep(.21,1.,t);
		gleam = 1.-.85*u;
	} else {
		float t = max(0.,age-.035*seed);
		float progress = min(1.,t/(.28+.197*seed));
		float stamp = max(0.,t-(1.-u)*(.072-.043*progress));
		vec3 v = ray*(1.37+2.65*seed)+vec3(0.,1.15,.67);
		pos = v*stamp*(1.-.76*stamp);
		// Gravity stays in world space even for a descending cast.
		vec3 g = transpose(mat3(MODEL_MATRIX))*vec3(0.,-4.9,0.);
		pos += g*stamp*stamp;
		tangent = v*(1.-1.52*t)+g*2.*t;
		width = (.013+.019*seed)*shape*(1.-.69*progress);
		opacity = smoothstep(.0,.06,t)*(1.-smoothstep(.42,1.,progress));
		gleam = .4+.5*seed;
	}
	vec2 along_view = (mat3(MODELVIEW_MATRIX)*tangent).xy;
	vec2 edge = vec2(-along_view.y,along_view.x)/max(.0001,length(along_view));
	VERTEX = (pos + transpose(mat3(MODELVIEW_MATRIX))*vec3(edge*width*UV.y,0.))*force;
}

void fragment() {
	float w = abs(UV.y);
	float core = 1.-smoothstep(.10,.72,w);
	vec3 rim = arrow ? vec3(.81,.21,.046) : tint.rgb*vec3(.26,.41,.81);
	vec3 glow = mix(rim,tint.rgb,1.-smoothstep(.16,.86,w));
	ALBEDO = mix(glow,vec3(1.,.99,.88),core*gleam);
	ALPHA = opacity*(1.-smoothstep(.68,1.,w));
}
