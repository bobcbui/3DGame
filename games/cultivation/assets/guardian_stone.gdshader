shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D stone_paint : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 stone_point;
varying vec3 stone_normal;

void vertex() {
	stone_point = VERTEX;
	stone_normal = NORMAL;
}

void fragment() {
	vec3 p = stone_point;
	vec3 n = normalize(stone_normal);
	vec3 w = pow(abs(n),vec3(4.0));
	w /= max(dot(w,vec3(1.0)),.001);
	vec3 grain = texture(stone_paint,p.zy*2.5).rgb*w.x + texture(stone_paint,p.xz*2.5).rgb*w.y
		+ texture(stone_paint,p.xy*2.5).rgb*w.z;
	float value = dot(grain,vec3(.27,.59,.14));
	float twist = sin(8.0*p.x + 4.1*p.z) + .31*sin(13.0*p.y-9.0*p.z);
	float bed = dot(p,vec3(2.8,6.5,1.7)) + .33*twist + .12*sin(15.0*p.z-8.0*p.x);
	float width = max(fwidth(bed),.002);
	float line = (1.0-smoothstep(.006,.013+width,abs(fract(bed)-.5))) * (1.0-smoothstep(.05,.21,width));
	float fault = dot(p,vec3(11.6,-5.3,8.8)) + .32*sin(25.0*p.z+17.0*p.y) + .42*(value-.5);
	float seam = abs(fract(fault)-.50);
	float chips = (1.0-smoothstep(.012,.041+fwidth(fault),seam))*smoothstep(.18,.76,sin(8.0*p.y+3.8*twist));
	float metal = smoothstep(.085,.19,COLOR.r-COLOR.b);
	vec3 rock = COLOR.rgb * (.78+.68*value) * (1.0-.49*chips);
	float sun = smoothstep(.25,.91,n.y);
	rock += vec3(.034,.037,.031)*sun*smoothstep(.33,.65,value);
	float mineral = line*(1.0-metal);
	ALBEDO = mix(mix(rock,COLOR.rgb*(.91+.22*value),metal),vec3(.045,.56,.50),mineral*.75);
	EMISSION = vec3(.025,.57,.53)*mineral*(.63+.11*sin(TIME*1.3));
	METALLIC = .55*metal;
	ROUGHNESS = mix(.85-.12*value,.35+.17*value,metal);
}
