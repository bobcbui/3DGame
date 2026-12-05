shader_type spatial;
varying vec2 plane;

void vertex() {
	plane = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 p = plane * vec2(1.13, 1.68);
	p.x += 0.5 * mod(floor(p.y), 2.0);
	vec2 id = floor(p);
	vec2 edge = 0.5 - abs(fract(p) - 0.5);
	float width = min(edge.x, edge.y);
	float bevel = smoothstep(0.007, max(0.045, fwidth(width)), width);
	float grain = fract(sin(dot(id, vec2(17.13, 43.51))) * 4375.37);
	vec3 stone = mix(vec3(0.54, 0.46, 0.37), vec3(0.72, 0.63, 0.49), grain);
	ALBEDO = mix(vec3(0.45, 0.39, 0.32), stone, bevel);
	ROUGHNESS = 0.87;
}

