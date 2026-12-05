shader_type spatial;
render_mode unshaded, cull_disabled, world_vertex_coords;
uniform sampler2D strata : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 coast;
varying vec3 ridge_normal;

void vertex() {
	coast = VERTEX;
	ridge_normal = NORMAL.y < 0.0 ? -NORMAL : NORMAL;
}

void fragment() {
	vec3 n = normalize(ridge_normal);
	vec3 weights = pow(abs(n),vec3(3.0));
	weights /= max(dot(weights,vec3(1.0)),.001);
	vec3 stone = texture(strata,coast.zy*vec2(.09,-.13)).rgb*weights.x
			+ texture(strata,coast.xz*.09).rgb*weights.y
			+ texture(strata,coast.xy*vec2(.09,-.13)).rgb*weights.z;
	float brush = sin(coast.z*.48+sin(coast.x*.52))*.10 + sin(coast.x*.76-coast.z*.38)*.06;
	float woods = smoothstep(.49,.89,n.y+brush)*smoothstep(-.3,2.8,coast.y);
	vec3 granite = mix(vec3(.20,.30,.35),stone*vec3(.52,.65,.67),.52);
	vec3 trees = mix(vec3(.12,.29,.28),vec3(.23,.38,.33),.50+brush*2.5);
	vec3 pigment = mix(granite,trees,woods);
	float light = .72+.35*max(dot(n,normalize(vec3(-.53,.72,-.45))),0.0);
	ALBEDO = mix(pigment*light,vec3(.24,.40,.48),.32);
}
