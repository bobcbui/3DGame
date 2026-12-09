shader_type spatial;

uniform vec4 pigment : source_color = vec4(.37,.25,.19,1.0);
uniform sampler2D grain_map : source_color, repeat_enable, filter_linear_mipmap_anisotropic;

void fragment() {
	float curl = texture(grain_map,UV*vec2(2.7,.40)).r;
	float fibers = texture(grain_map,UV*vec2(17.0,1.15)+vec2(curl*.35,0.0)).r;
	float ring = 0.5 + 0.5 * sin(UV.x * 136.0 + curl * 7.5);
	float grain = mix(ring,0.5,smoothstep(.014,.064,fwidth(UV.x)));
	ALBEDO = pigment.rgb * (.80 + .20*curl + .13*fibers + .12*grain);
	AO = .89 + .11 * grain;
	ROUGHNESS = .77 + .12 * fibers;
	SPECULAR = .23;
}
