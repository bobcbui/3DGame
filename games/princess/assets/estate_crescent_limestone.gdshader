shader_type spatial;
render_mode world_vertex_coords, cull_disabled;

uniform sampler2D limestone : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 face_at;
varying vec3 rock_normal;

void vertex() {
	face_at = VERTEX;
	rock_normal = NORMAL;
}

void fragment() {
	vec3 weight = abs(normalize(rock_normal));
	weight = weight*weight;
	weight /= max(.001,dot(weight,vec3(1.0)));
	vec3 chalk = texture(limestone,face_at.zy*.145).rgb*weight.x
		+texture(limestone,face_at.xz*.143).rgb*weight.y
		+texture(limestone,face_at.xy*.147).rgb*weight.z;
	float mineral = dot(chalk,vec3(.29,.55,.16));
	float surface_scale = length(dFdx(face_at))+length(dFdy(face_at));
	float macro = texture(limestone,face_at.xz*.055+vec2(face_at.y*.021,-face_at.y*.025)).b;
	float sharp = 1.0-smoothstep(.11,.72,surface_scale);
	float axis = dot(face_at.xz,vec2(.19,.36))+face_at.y*.081;
	float warp = (macro-.5)*.85+.093*sin(face_at.y*.46+face_at.z*.22)+.16*sin(face_at.z*.25);
	float segment = floor(axis+warp);
	float offset = fract(sin(segment*17.42)*2774.13);
	float joint_distance = abs(fract(axis+warp)-mix(.30,.70,offset));
	float interrupted = smoothstep(.32,.71,mineral*.52+macro*.34+offset*.21);
	float joint = (1.0-smoothstep(.011,.056,joint_distance))*interrupted;
	float lip = smoothstep(.038,.078,joint_distance)*(1.0-smoothstep(.084,.156,joint_distance))*interrupted;
	float seam = abs(fract(face_at.y*.309+face_at.z*.097+macro*.53)-.5);
	float bedding = (1.0-smoothstep(.016,.068,seam))*smoothstep(.43,.75,macro);
	float moss = smoothstep(.41,.67,rock_normal.y)*smoothstep(.53,.71,macro+mineral*.15);
	vec3 shadow = vec3(.382,.429,.482);
	vec3 sunward = vec3(.589,.605,.579);
	vec3 color = mix(shadow,sunward,smoothstep(.24,.80,mineral*.69+macro*.33));
	color *= 1.0-.16*joint-.089*bedding;
	color += vec3(.037,.045,.050)*lip*(.36+.64*sharp);
	ALBEDO = mix(color,vec3(.285,.353,.242),moss*.46);
	AO = 1.0-.20*joint-.09*bedding;
	ROUGHNESS = .88+.085*mineral;
	SPECULAR = .19;
	float bump = (mineral*.023-joint*.020-bedding*.013)*sharp;
	vec3 tangent = cross(dFdy(VERTEX),NORMAL);
	vec3 bitangent = cross(NORMAL,dFdx(VERTEX));
	float area = dot(dFdx(VERTEX),tangent);
	vec3 slope = (tangent*dFdx(bump)+bitangent*dFdy(bump))*sign(area);
	NORMAL = normalize(NORMAL*max(abs(area),.000001)-slope);
}
