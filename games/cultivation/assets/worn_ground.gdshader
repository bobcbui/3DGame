shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha, specular_disabled;
uniform vec4 earth : source_color;
uniform vec4 grit : source_color;
float noise_at(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f*f*(3.0-2.0*f);
	vec4 n = fract(sin(dot(i,vec2(127.1,311.7))+vec4(0,127.1,311.7,438.8))*43758.54);
	return mix(mix(n.x,n.y,f.x),mix(n.z,n.w,f.x),f.y);
}
void fragment() {
	float coarse = noise_at(UV*3.6);
	float grain = noise_at(UV*28.0);
	ALBEDO = mix(earth.rgb,grit.rgb,.50*coarse+.27*grain);
	ROUGHNESS = .95;
	ALPHA = 1.0-smoothstep(.66,1.0,UV2.x+.09*(coarse-.5));
}
