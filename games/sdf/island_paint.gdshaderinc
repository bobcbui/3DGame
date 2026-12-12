// Shared meadow pigments, specified in display space for both renderers.
vec3 pigment(vec3 rgb) {
	return OUTPUT_IS_SRGB ? rgb : pow(rgb, vec3(2.2));
}

vec3 meadow_color(float pigment_value) {
	return mix(vec3(0.205, 0.490, 0.329), vec3(0.617, 0.773, 0.315), smoothstep(0.06, 0.98, pigment_value));
}

vec2 grain_hash(vec2 p) {
	vec3 k = fract(p.xyx * vec3(.1031, .1030, .0973));
	k += dot(k, k.yzx + 33.33);
	return fract((k.xx + k.yz) * k.zy);
}

float grain(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(grain_hash(cell).x, grain_hash(cell + vec2(1,0)).x, f.x),
	           mix(grain_hash(cell + vec2(0,1)).x, grain_hash(cell + vec2(1,1)).x, f.x), f.y);
}
