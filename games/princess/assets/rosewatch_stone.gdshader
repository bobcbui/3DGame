shader_type spatial;
render_mode world_vertex_coords;
uniform sampler2D aggregate : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 pigment : source_color = vec4(.75,.69,.61,1.0);
uniform bool plaster = false;
uniform bool joints = true;
varying vec3 point;
varying vec3 orientation;

void vertex() {
	point = VERTEX;
	orientation = NORMAL;
}

vec2 ashlar(vec2 p) {
	vec2 stone = p / vec2(1.18,.52);
	stone.x += .5*mod(floor(stone.y),2.0);
	vec2 cell = floor(stone);
	vec2 interior = min(fract(stone),1.0-fract(stone));
	vec2 blur = fwidth(stone);
	vec2 edge = 1.0-smoothstep(vec2(.011),vec2(.028)+blur*.65,interior);
	float mortar = max(edge.x,edge.y) * (1.0-smoothstep(.03,.27,max(blur.x,blur.y)));
	float shift = fract(sin(dot(cell,vec2(25.46,83.12)))*3187.3);
	return vec2(mortar,shift);
}

void fragment() {
	vec3 n = abs(normalize(orientation));
	vec3 weights = n*n;
	weights /= max(.001,dot(weights,vec3(1.0)));
	vec3 texture_grain = texture(aggregate,point.zy*.56).rgb*weights.x
		+texture(aggregate,point.xz*.65).rgb*weights.y
		+texture(aggregate,point.xy*.56).rgb*weights.z;
	float grain = dot(texture_grain,vec3(.30,.52,.18));
	if (plaster) {
		float trowel = dot(texture(aggregate,point.xz*.091+point.y*.048).rgb,vec3(.30,.52,.18));
		ALBEDO = pigment.rgb * (.72+.16*trowel+.11*grain);
	} else if (joints) {
		vec2 course = ashlar(point.zy)*weights.x+ashlar(point.xy)*weights.z;
		vec3 limestone = pigment.rgb * mix(.82,1.04,grain) * (.96+.08*course.y);
		ALBEDO = mix(limestone, limestone * vec3(.80,.75,.66), course.x*.64);
		AO = 1.0-.24*course.x;
		ALBEDO *= mix(vec3(.94,.97,1.),vec3(1.04,1.02,.98),course.y);
	} else {
		vec3 chips = texture(aggregate,point.zy*1.86).rgb*weights.x
			+texture(aggregate,point.xz*1.86).rgb*weights.y
			+texture(aggregate,point.xy*1.86).rgb*weights.z;
		float glints = dot(chips,vec3(.30,.52,.18));
		ALBEDO = pigment.rgb * (.76 + .26 * grain + .19 * glints);
		AO = .86 + .14 * glints;
	}
	ROUGHNESS = .86;
}
