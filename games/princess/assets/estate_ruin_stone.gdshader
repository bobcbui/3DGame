shader_type spatial;
render_mode world_vertex_coords, cull_disabled;

uniform sampler2D limestone : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 pigment : source_color = vec4(0.64,0.64,0.55,1.0);
uniform float moss : hint_range(0.0,1.0) = 0.65;
uniform float base_height = 0.0;
varying vec3 position_at;
varying vec3 surface_normal;

float grain_hash(vec2 p) {
	p = fract(p * vec2(0.1079, 0.0923));
	p += dot(p,p.yx + 37.13);
	return fract(p.x * p.y);
}

float patches(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f *= f * (3.0 - 2.0 * f);
	return mix(mix(grain_hash(i), grain_hash(i+vec2(1,0)), f.x),
		mix(grain_hash(i+vec2(0,1)), grain_hash(i+vec2(1,1)), f.x), f.y);
}

void vertex() {
	position_at = VERTEX;
	surface_normal = NORMAL;
}

void fragment() {
	vec3 p = position_at;
	vec3 n = normalize(surface_normal);
	vec3 weights = n*n;
	vec3 rock = texture(limestone,p.zy*0.37).rgb*weights.x
		+ texture(limestone,p.xz*0.41).rgb*weights.y
		+ texture(limestone,p.xy*0.37).rgb*weights.z;
	float front = patches(vec2(p.x+p.z*0.79,p.y*0.86)*0.72);
	float flecks = patches(p.xz*0.45+p.y*vec2(1.64,-0.81));
	float damp = 1.0 - smoothstep(0.15,3.15,p.y-base_height);
	float growth = smoothstep(0.36,0.78,front*0.62+flecks*0.29+damp*0.22+max(n.y,0.0)*0.11);
	vec3 limestone_tint = pigment.rgb * (0.61+rock*0.62) * (0.86+front*0.20);
	vec3 moss_tint = mix(vec3(0.15,0.20,0.088),vec3(0.33,0.38,0.17),flecks);
	ALBEDO = mix(limestone_tint,moss_tint,growth*moss);
	ROUGHNESS = mix(0.88,0.96,growth);
	SPECULAR = 0.21;
}
