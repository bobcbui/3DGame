shader_type spatial;
varying vec2 deck;

void vertex() {
	deck = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 grid = deck / vec2(2.35, 3.1);
	grid.y += mod(floor(grid.x), 2.0) * 0.5;
	vec2 local = fract(grid);
	vec2 rim = min(local, 1.0 - local) * vec2(2.35, 3.1);
	float seam = min(rim.x, rim.y);
	float aa = max(fwidth(seam), 0.004);
	float panel = smoothstep(0.003, aa + 0.016, seam);
	vec2 id = floor(grid);
	float batch = fract(sin(dot(id, vec2(19.7, 23.4))) * 6528.39);
	float wear = sin(deck.x * 3.7 + sin(deck.y * 2.8)) * sin(deck.y * 0.57);
	vec3 coat = mix(vec3(0.37, 0.16, 0.095), vec3(0.53, 0.26, 0.15), batch * 0.7 + wear * 0.12);
	float head = length(rim - vec2(0.075));
	ALBEDO = mix(vec3(0.28, 0.16, 0.12), coat, panel) + 0.075 * (1.0 - smoothstep(0.019, 0.033 + aa, head));
	ROUGHNESS = 0.78;
	METALLIC = 0.12;
}

