shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// A broken outer curl and finer returning ripple. Each stays where the
// stroke landed, so the wake also follows turns and stops.
uniform float age = 0.0;
uniform float effort = 0.0;
uniform float amplitude = 1.0;
uniform float daylight = 1.0;
uniform float seed = 0.0;
varying vec2 offset;

void vertex() {
	offset = VERTEX.xz;
}

void fragment() {
	vec2 p = offset;
	p.y *= 1.0 - 0.22 * effort;
	float span = length(p);
	vec2 direction = p / max(span, .001);
	float phase = dot(direction, vec2(9.2, 6.1)) + seed + 2.6 * age;
	float scallop = sin(phase) * .037 + sin(direction.x * 23.6 + direction.y * 19.7 - seed) * .014;
	float radius = .145 + (.67 + .22 * effort) * age * (1.8 - .8 * age);
	float edge = span - radius * (1.0 + scallop);
	float aa = clamp(fwidth(span), .003, .12);
	float crests = .54 + .21 * sin(phase) + .25 * cos(direction.y * 30. + seed + direction.x * 13.);
	float width = mix(.009, .035, crests) * (1. - .48 * age);
	float rim = 1. - smoothstep(width, width + aa, abs(edge));
	float echo = 1. - smoothstep(.009, .009 + aa, abs(edge + .112 + .025 * sin(phase)));
	float gaps = smoothstep(.12, .52, crests);
	// At cruising speed only the sides survive as a forked wake.
	float sides = mix(1., smoothstep(.56, .96, abs(direction.x)), smoothstep(.03, .68, effort));
	float foam = rim * gaps + echo * (1. - .8 * gaps) * .67;
	float wash = .26 * (1. - smoothstep(.02, .17, abs(edge + .07)));
	float fade = (1. - smoothstep(.12, 1., age)) * amplitude * sides;
	ALBEDO = mix(vec3(.16,.79,.81),vec3(.88,1.,.96),clamp(foam * 1.2,0.,1.)) * mix(vec3(.38,.65,.84),vec3(1.),daylight);
	ALPHA = min(.76,(foam * .74 + wash) * fade);
}
