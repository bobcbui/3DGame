shader_type spatial;
render_mode world_vertex_coords;
uniform sampler2D stone : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec2 ground;
void vertex(){ ground=VERTEX.xz; }
void fragment(){
	vec2 tile=floor(ground/4.0);
	vec2 joint=min(fract(ground/4.0),1.0-fract(ground/4.0));
	float grain=texture(stone,ground*.68).r;
	float broad=texture(stone,ground*.082).g;
	float seam=smoothstep(.002,.013,min(joint.x,joint.y)+(grain-.5)*.014);
	float slabs=fract(sin(dot(tile,vec2(13.71,42.55)))*13141.55);
	vec3 dust=mix(vec3(.285,.282,.254),vec3(.46,.414,.337),broad*.6+slabs*.32);
	float paint=(1.0-smoothstep(.06,.13,abs(abs(ground.x)-10.0)))*smoothstep(.22,.32,fract(ground.y*.22));
	ALBEDO=mix(dust*(.73+.37*grain)*mix(.56,1.0,seam),vec3(.52,.37,.16),paint*.76);
	ROUGHNESS=.88;
}
