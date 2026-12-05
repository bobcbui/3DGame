shader_type spatial;
render_mode world_vertex_coords, diffuse_burley, specular_disabled;
uniform sampler2D turf : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D trail : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform bool sanctuary = false;
uniform sampler2D road_mask : repeat_disable, filter_linear;
uniform float road_mask_span = 320.0;
varying vec3 ground_pos;
varying float ground_up;
void vertex(){
	ground_pos = VERTEX;
	ground_up = NORMAL.y;
}
void fragment(){
	vec2 p = ground_pos.xz;
	vec2 uv = p * .23;
	float meadow = texture(turf,uv).g*.65 + texture(turf,uv*.33+vec2(.21,.54)).g*.35;
	float earth = texture(trail, uv*.77).r;
	float path = texture(road_mask, p/road_mask_span+vec2(0.5)).r;
	path = smoothstep(0.19,0.79,path+(meadow-0.5)*min(path,0.25));
	float variation = .5+.27*sin(p.x*.19)+.19*cos(p.y*.15);
	vec3 grass = mix(vec3(.245,.415,.183),vec3(.405,.56,.26),variation) * (.72+.56*meadow);
	float rock = smoothstep(.065,.34,1.0-ground_up)*smoothstep(7.0,18.0,ground_pos.y);
	vec2 stone_uv = vec2(dot(p,vec2(.19,.14)),ground_pos.y*.30);
	float strata = .55 + .45*sin(ground_pos.y*2.2 + p.x*.027 + p.y*.039 + texture(trail,stone_uv*.28).r*2.1);
	float stone_detail = texture(trail,stone_uv).r;
	vec3 stone = mix(vec3(.33,.36,.31),vec3(.47,.45,.36),strata*.42) * (.70+.55*stone_detail);
	grass = mix(grass,stone,rock);
	if (sanctuary){
		grass = mix(grass,vec3(.27,.42,.39),.45);
		path = .55*(1.0-smoothstep(.9,2.4,abs(p.x)));
	}
	ALBEDO = mix(grass,vec3(.57,.425,.272)*(.79+.45*earth),path);
	ROUGHNESS = .95;
}
