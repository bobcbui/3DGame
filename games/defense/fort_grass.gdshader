shader_type spatial;

uniform vec4 shaded_grass : source_color = vec4(0.345, 0.435, 0.382, 1.0);
uniform vec4 sunlit_grass : source_color = vec4(0.443, 0.528, 0.415, 1.0);

varying vec2 ground;

float hash_cell(vec2 cell) {
	vec3 p = fract(vec3(cell.xyx) * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float meadow(vec2 position) {
	vec2 cell = floor(position);
	vec2 w = smoothstep(vec2(0.0), vec2(1.0), fract(position));
	return mix(mix(hash_cell(cell), hash_cell(cell + vec2(1, 0)), w.x),
		mix(hash_cell(cell + vec2(0, 1)), hash_cell(cell + vec2(1)), w.x), w.y);
}

void vertex() {
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float patch = 0.72 * meadow(ground * 0.32) + 0.28 * meadow(ground * 1.41);
	vec3 field = mix(shaded_grass.rgb, sunlit_grass.rgb, smoothstep(0.12, 0.84, patch));
	vec2 cell = ground * 6.0;
	float seed = hash_cell(floor(cell));
	vec2 stroke = fract(cell) - vec2(0.27 + seed * 0.42, 0.5);
	stroke.x += stroke.y * (seed - 0.5);
	float fade = 1.0 - smoothstep(0.10, 0.42, max(fwidth(cell.x), fwidth(cell.y)));
	float blade = (1.0 - smoothstep(0.6, 1.0, length(stroke * vec2(11.0, 3.2)))) * fade;
	ALBEDO = field + vec3(0.015, 0.018, 0.009) * blade * smoothstep(0.36, 0.84, seed);
	ROUGHNESS = 0.96;
}
