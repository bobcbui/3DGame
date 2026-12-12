shader_type spatial;

uniform bool masonry;
uniform float damp = 0.;
uniform sampler2D limestone : source_color, repeat_enable, filter_linear_mipmap_anisotropic;

float grain(vec2 p) {
	return fract(sin(dot(p, vec2(63.25, 19.11))) * 4371.797);
}

void fragment() {
	vec2 across = UV.yx;
	float board = floor(across.y / 0.37);
	float joint = smoothstep(0.002, 0.011, min(mod(across.y, 0.37), 0.37 - mod(across.y, 0.37)));
	float knots = sin(across.x * 6.0 + sin(across.x * 14.0 + across.y * 34.0));
	float lines = sin(across.y * 92.0 + knots * 0.35 + across.x * 1.6);
	vec3 wood = vec3(0.315, 0.179, 0.098) * (0.48 + joint * 0.62);
	wood *= 1.0 + (grain(vec2(board, 3.0)) - 0.5) * 0.21 + lines * 0.054;
	vec2 block = vec2(across.x + mod(floor(across.y / 0.71), 2.0) * 0.28, across.y) / vec2(0.73, 0.71);
	vec2 edge = min(fract(block), 1.0 - fract(block));
	float stone_joint = smoothstep(0.012, 0.048, min(edge.x, edge.y));
	vec3 stone = texture(limestone, across * 0.22).rgb * (0.75 + stone_joint * 0.22);
	stone *= 0.90 + grain(floor(block)) * 0.16;
	// Stagger end joints so a bridge reads as planks, including at dusk.
	float end_cap = abs(fract(across.x/2.72+grain(vec2(board,13.0)))-.5)*2.72;
	float aa = max(.006,fwidth(across.x)*.5);
	wood *= mix(.62,1.,smoothstep(.003,.012+aa,end_cap));
	float wet = smoothstep(.18,.70,sin(across.y*.94)*.32+sin(across.x*4.+lines*.14)*.15+.28);
	ALBEDO = (masonry ? stone : wood) * (1.-wet*.12);
	float patina = grain(floor(across*vec2(6.,18.)));
	ROUGHNESS = mix((masonry ? .85 : .72) - wet*.31,.28+.14*patina,damp);
	SPECULAR = .32+.13*damp;
	if (damp > .0) {
		// Reflected blue cave fill falls away at the side of each plank.
		ALBEDO *= vec3(.92,.93,1.07)*(.81+.34*patina);
		EMISSION = vec3(.019,.031,.054)*joint*(.27+.73*wet)*damp;
	}
}
