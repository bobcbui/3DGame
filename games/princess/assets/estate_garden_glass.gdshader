shader_type spatial;
render_mode unshaded;

// The six panes share a single material, including in the construction preview.
// Project in lantern space so neither world rotation nor scale affects the frost.
uniform float flame_strength : hint_range(0.0, 1.0) = 0.0;
varying vec3 local;

void vertex() {
	local = VERTEX;
}

void fragment() {
	float u = fract(atan(local.z, local.x) * (3.0 / PI));
	float v = clamp((local.y - .95) / .30, 0., 1.);
	vec2 panel = vec2(u, v) * 2.0 - 1.0;
	float rim = smoothstep(.58, 1., max(abs(panel.x), abs(panel.y)));
	float wick = .02 * sin(TIME * 2.9) * flame_strength;
	vec2 d = (panel - vec2(.0, wick - .10)) * vec2(.73, .96);
	float pool = exp(-1.44 * dot(d, d));
	vec3 amber = mix(vec3(.78,.44,.19), vec3(1.,.64,.23), flame_strength);
	vec3 light = mix(amber, vec3(1.,.939,.694), pool);
	light *= 1. - .22 * rim;
	ALBEDO = OUTPUT_IS_SRGB ? light : pow(light, vec3(2.2));
	EMISSION = flame_strength * pool * vec3(.26, .12, .035);
}
