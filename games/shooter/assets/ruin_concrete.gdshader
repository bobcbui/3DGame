shader_type spatial;
render_mode world_vertex_coords;
uniform sampler2D aggregate : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 base_color : source_color = vec4(.51,.49,.44,1.0);
varying vec3 surface;
varying vec3 surface_normal;
void vertex(){
	surface=VERTEX;
	surface_normal=NORMAL;
}
void fragment(){
	vec3 blend=abs(normalize(surface_normal));
	blend*=blend;
	blend/=max(.001,blend.x+blend.y+blend.z);
	float texture_grain=texture(aggregate,surface.zy*1.22).r*blend.x+
		texture(aggregate,surface.xz*1.22).r*blend.y+texture(aggregate,surface.xy*1.22).r*blend.z;
	float exposure=texture(aggregate,(surface.xz+vec2(surface.y*.2,surface.y*.7))*.18).g;
	float drips=texture(aggregate,vec2(surface.x+surface.z,surface.y*.13)*.39).r;
	float weather=mix(.61,1.06,texture_grain)*mix(.74,1.05,exposure);
	ALBEDO=base_color.rgb*weather*mix(.83,1.08,mix(drips,.68,blend.y));
	ROUGHNESS=.91;
}
