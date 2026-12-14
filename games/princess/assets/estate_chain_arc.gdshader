shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;

uniform float age;
varying float power;
varying float pulse;

void vertex() {
	float primary = INSTANCE_CUSTOM.y;
	float return_stroke = INSTANCE_CUSTOM.z;
	float t = age - (1.0 - primary) * .065;
	float advance = smoothstep(-.025, .061, t);
	float front = 1.0 - smoothstep(advance, advance + .08, VERTEX.z);
	float trail = 1.0 - smoothstep(.54, .95, t);
	float first = 1.0 - smoothstep(.066, .19, t);
	float echo = 1.0 - smoothstep(.05, .19, abs(t - .22));
	pulse = max(first, echo * .87);
	power = step(0., t) * front * trail * (.44 + pulse * .56);
	power *= 1. - return_stroke * smoothstep(.21,.44,t);
	float along = length(MODELVIEW_MATRIX[2].xyz);
	float size = clamp(.052 + .027 * along, .06, .345) + return_stroke * .17;
	float a = 6.283185 * INSTANCE_CUSTOM.x + .42 * sin(t * 18.) + 1.6 * smoothstep(.16,.195,t) + 1.1 * smoothstep(.39,.47,t);
	vec2 p = mat2(vec2(cos(a),sin(a)), vec2(-sin(a),cos(a))) * VERTEX.xy;
	vec2 side = vec2(MODELVIEW_MATRIX[1].z,-MODELVIEW_MATRIX[0].z);
	side = dot(side,side) < .0001 ? vec2(1.,0.) : normalize(side);
	float width = (.038 + primary * .017 + return_stroke * .028) * (.57 + .43 * pulse);
	if (UV.y < 1.5) {
		float arc = sin(3.14159265 * VERTEX.z) * min(.83, along * .21);
		VERTEX.xy = p * size + side * (UV.x * width);
		VERTEX.y += arc * (1. - return_stroke) * (.84 + .16 * cos(7. * t + a));
	} else {
		float seed = UV.x;
		float u = clamp((t - .025 - .105*seed) / (.44 + .43*seed), 0., 1.);
		float angle = seed * 6.283185 + INSTANCE_CUSTOM.x * 4. + .57 * u;
		vec2 frame = VERTEX.xy;
		VERTEX.xy = vec2(0.);
		vec2 offset = vec2(cos(angle),sin(angle)) * (.09 + u * (.34 + .53 * seed));
		offset.y += 1.7 * u * (1. - u);
		vec2 glint = offset + mat2(vec2(cos(angle),sin(angle)), vec2(-sin(angle),cos(angle))) * frame;
		// The transverse basis is unscaled. Undo longitudinal stretch for
		// the billboard before projecting onto the local axis.
		VERTEX += transpose(mat3(MODELVIEW_MATRIX)) * vec3(glint,0.) / vec3(1.,1.,max(.000001,along*along));
		power = (1. - return_stroke) * smoothstep(.0,.08,u) * (1. - smoothstep(.24,1.,u));
	}
}

void fragment() {
	float edge = abs(UV.x);
	float core = 1. - smoothstep(.19,.94,edge);
	vec3 frost = vec3(.32,.83,1.);
	vec3 violet = vec3(.49,.23,.97);
	vec3 hot = mix(violet, frost, pulse);
	ALBEDO = UV.y > .5 ? mix(hot,vec3(1.),core) : violet;
	if (UV.y > 1.5) { ALBEDO = mix(frost,vec3(1.),.64); }
	ALPHA = power * (UV.y > .5 ? .97 : .62 * (1. - smoothstep(.0,3.9,edge)));
}
