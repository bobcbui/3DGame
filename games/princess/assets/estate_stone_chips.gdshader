shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
uniform float age = 0.;
uniform vec3 left;
uniform vec3 right;
uniform float size_factor = 1.;
uniform vec4 hot : source_color;
varying vec3 tone;

void vertex() {
	float seed = UV2.y;
	float t = age / sqrt(size_factor);
	float speed = 2.6 + 4.7 * seed;
	float h = t * (speed - t * 10.);
	float spin = 5. * seed + (6. + seed * 9.) * t;
	mat2 roll = mat2(vec2(cos(spin),sin(spin)),vec2(-sin(spin),cos(spin)));
	VERTEX.xy = roll * VERTEX.xy;
	NORMAL.xy = roll * NORMAL.xy;
	float facet = smoothstep(-.3,.25,dot(NORMAL,vec3(.3,.75,-.54)));
	vec3 stone = mix(vec3(.048,.049,.069),vec3(.25,.23,.21),facet);
	float spark = step(.72,fract(seed*9.));
	tone = mix(stone, hot.rgb * (.78 + .48 * facet), max(spark,1.-smoothstep(.02,.21,t)));
	VERTEX *= 1.-smoothstep(speed*.076, speed*.101,t);
	VERTEX += vec3(UV.x*(t+.048),max(h,0.)+.07,UV.y*(t+.048));
	VERTEX = mix(left,right,UV2.x)+VERTEX*size_factor;
}

void fragment() {
	ALBEDO = tone;
}
