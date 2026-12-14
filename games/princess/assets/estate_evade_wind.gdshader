shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;

// In the fixed frame of the dodge, -Z points toward safety.
uniform vec4 motion = vec4(0.);
uniform vec3 mint : source_color = vec3(.33, 1., .81);
uniform vec3 gold : source_color = vec3(1., .78, .36);
varying float opacity;
varying float warmth;

void vertex() {
	vec3 ray = VERTEX;
	float side = sign(ray.x);
	float age = motion.w;
	float u = UV.x;
	float arch = sin(PI*u);
	float width;
	vec3 tangent;
	if (UV2.x < 1.5) {
		// Opposite banks of wind rise at different heights. The outer
		// filament draws a shorter, slightly delayed arc along each bank.
		float trim = UV2.x;
		float t = clamp((age - .032*trim) / (.39 - .04*trim), 0., 1.);
		float open_arc = 1. - pow(1. - min(1., t*2.7), 2.);
		float tail = .75*smoothstep(.10, 1., t) + .08*trim;
		float lead = .46 + .54*open_arc - .11*trim;
		float a = mix(tail, lead, u);
		float curl = sin(PI*a);
		float slope = PI*cos(PI*a);
		float spread = .42 + .24*open_arc + .08*t;
		float rise = .21 + .16*side;
		float x = side*(.24 + spread*curl + .105*trim);
		float y = .27 + .58*a + rise*curl + .085*side + .10*t + side*.072*trim;
		float z = .86 - 1.58*a + .12*cos(PI*a) + .10*side;
		VERTEX = vec3(x,y,z) + motion.xyz*a;
		tangent = vec3(side*spread*slope, .58 + rise*slope, -1.58 - .12*PI*curl) + motion.xyz;
		width = mix(.052, .015, trim)*arch*(.68 + .32*u)*(1. - .67*t);
		opacity = smoothstep(-.055, .09, t)*(1. - smoothstep(.35, 1., t));
		warmth = max(trim, .74*smoothstep(.65, .98, u));
	} else {
		// The leaves peel away from the wind, coast and fall. Their long
		// axes bank with the current instead of forming radial spokes.
		float seed = UV2.y;
		float t = clamp((age - .066*seed) / (.33 + .14*seed), 0., 1.);
		float drift = 1. - (1. - t)*(1. - t);
		float bank = sin(seed*TAU + t*3.9);
		vec3 origin = vec3(side*.16, .38 + .25*seed, .06);
		vec3 lift = vec3(0., 1.06*t - .99*t*t, 0.);
		vec3 axis = normalize(vec3(.32*ray.x, .23 + .38*bank, -1.));
		float span = (.10 + .12*seed)*(1. - .47*t);
		VERTEX = origin + ray*drift + lift + motion.xyz*(.12 + .43*seed);
		VERTEX += axis*(u - .5)*span + vec3(0., .018*bank*arch, 0.);
		tangent = axis*span + vec3(0., .018*bank*PI*cos(PI*u), 0.);
		width = (.016 + .018*seed)*arch*(.55 + .45*abs(bank));
		opacity = smoothstep(0., .12, t)*(1. - smoothstep(.43, 1., t));
		warmth = step(.55, seed);
	}
	// Keep even a grazing stroke visible without turning its path to camera.
	vec2 axis_xy = (mat3(MODELVIEW_MATRIX)*tangent).xy;
	vec2 normal = vec2(-axis_xy.y, axis_xy.x) / max(.001, length(axis_xy));
	VERTEX += transpose(mat3(MODELVIEW_MATRIX))*vec3(normal*width*UV.y, 0.);
}

void fragment() {
	float side = abs(UV.y);
	float vein = 1. - smoothstep(.07, .37, abs(UV.y + .24));
	vec3 edge = mix(mint, gold, warmth);
	ALBEDO = mix(edge, vec3(1., .99, .88), vein);
	ALPHA = opacity*(.74 + .26*vein)*(1. - smoothstep(.40, 1., side));
}
