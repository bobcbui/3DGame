shader_type spatial;
render_mode world_vertex_coords;

uniform sampler2D aggregate : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec2 quay_edge[11];
uniform vec4 quay_bounds;
uniform int quay_edge_count = 0;
uniform float deck_width = 0.0;
varying vec3 site;

vec2 stone_seed(vec2 cell) {
	return fract(sin(vec2(dot(cell,vec2(97.6,43.9)),dot(cell,vec2(37.1,113.8))))*4371.12);
}

float quay_distance(vec2 point) {
	float distance_squared = 9.0;
	if (any(lessThan(point,quay_bounds.xy)) || any(greaterThan(point,quay_bounds.zw))) {
		return sqrt(distance_squared);
	}
	for (int i=1; i<quay_edge_count; i++) {
		vec2 offset = point-quay_edge[i-1];
		vec2 segment = quay_edge[i]-quay_edge[i-1];
		vec2 nearest = offset-segment*clamp(dot(offset,segment)/max(dot(segment,segment),.001),0.0,1.0);
		distance_squared = min(distance_squared,dot(nearest,nearest));
	}
	return sqrt(distance_squared);
}

void vertex() {
	site = VERTEX;
}

void fragment() {
	vec2 ground = site.xz;
	vec3 mineral = texture(aggregate,ground*.54).rgb;
	vec3 grain = texture(aggregate,ground*1.24+vec2(.62,.38)).rgb;
	vec2 plan = ground/vec2(.91,.72)+vec2(mineral.r-grain.r,mineral.b-grain.b)*.102;
	vec2 cell = floor(plan);
	vec2 local = fract(plan);
	vec2 center = vec2(0.0);
	vec2 second_center = vec2(0.0);
	vec2 third_center = vec2(0.0);
	float body = 8.0;
	float second = 8.0;
	float third = 8.0;
	vec2 pigment_seed = vec2(0.0);
	for (int row=-1;row<=1;row++) {
		for (int column=-1;column<=1;column++) {
			vec2 neighbor = vec2(float(column),float(row));
			vec2 seed = stone_seed(cell+neighbor);
			vec2 candidate = neighbor+.5+(seed-.5)*.83-local;
			float dist = dot(candidate,candidate);
			if (dist<body) {
				third = second;
				third_center = second_center;
				second = body;
				second_center = center;
				body = dist;
				center = candidate;
				pigment_seed = seed;
			} else if (dist<second) {
				third = second;
				third_center = second_center;
				second = dist;
				second_center = candidate;
			} else if (dist<third) {
				third = dist;
				third_center = candidate;
			}
		}
	}
	float nearest_edge = (second-body)/max(.24,2.0*length(second_center-center));
	float next_edge = (third-body)/max(.24,2.0*length(third_center-center));
	float edge = min(nearest_edge,next_edge);
	float corner = 1.0-smoothstep(.009,.043,max(nearest_edge,next_edge));
	float surface = dot(mineral,vec3(.26,.56,.18));
	float fleck = dot(grain,vec3(.23,.58,.19));
	float weather = smoothstep(.29,.74,surface*.58+fleck*.42);
	float join = max(0.0,edge-corner*.007+(fleck-.5)*.013);
	float aa = clamp(fwidth(join)*.55,.0018,.046);
	float footprint = max(fwidth(plan.x),fwidth(plan.y));
	float detail = 1.0-smoothstep(.045,.158,footprint);
	float width = mix(.0075,.0185,weather);
	float mortar = (1.0-smoothstep(width-aa,width+aa,join))*mix(.48,1.0,detail);
	float rim = smoothstep(width,width+.011,join)*(1.0-smoothstep(width+.019,width+.042,join))*detail;
	float seed = fract(pigment_seed.x*1.61+pigment_seed.y*.53);
	float hue = mix(.5,smoothstep(.07,.91,seed),mix(.66,1.0,detail));
	vec3 slate = mix(vec3(.392,.405,.450),vec3(.533,.503,.464),hue);
	slate *= mix(.86,1.12,weather);
	vec2 chip_axis = normalize(pigment_seed-vec2(.4999,.5001));
	float chip = abs(dot(center,chip_axis)+.118+(fleck-.5)*.036);
	float hairline = (1.0-smoothstep(.004,.020+aa,chip))*smoothstep(.79,.93,pigment_seed.x)*smoothstep(.035,.10,edge)*detail;
	slate += vec3(.043,.046,.048)*rim*mix(.67,1.0,weather);
	slate *= 1.0-hairline*.17;
	float patina = texture(aggregate,ground*.218+1.1).g;
	float shore_distance = quay_distance(ground);
	float damp_breaks = smoothstep(.25,.68,patina*.76+surface*.24);
	float wet = (1.0-smoothstep(.22,2.08,shore_distance+(patina-.48)*.88))*damp_breaks;
	float rail_distance = min(UV.y,deck_width-UV.y);
	float rail_edge = deck_width>.0 ? 1.0-smoothstep(.03,.64,rail_distance) : 0.0;
	float tucked_edge = max(rail_edge,1.0-smoothstep(.16,1.38,shore_distance));
	float moss = smoothstep(.44,.73,fleck*.47+patina*.53+tucked_edge*.14)*mortar;
	float wet_face = wet*(1.0-mortar);
	slate = mix(slate,slate*vec3(.66,.76,.85),wet_face*.72);
	vec3 seam_color = mix(vec3(.302,.291,.277),vec3(.194,.271,.137),moss*.91);
	ALBEDO = mix(slate,seam_color,mortar*.77);
	AO = 1.0-.16*mortar;
	ROUGHNESS = mix(mix(.89,.81,weather),.31,wet_face);
	SPECULAR = mix(.19,.57,wet_face);
	float height = (.0052*smoothstep(width,width+.032,join)+surface*.0017+fleck*.0011)
		*detail;
	vec3 across = cross(dFdy(VERTEX),NORMAL);
	vec3 along = cross(NORMAL,dFdx(VERTEX));
	float area = dot(dFdx(VERTEX),across);
	vec3 gradient = (across*dFdx(height)+along*dFdy(height))*sign(area);
	NORMAL = normalize(NORMAL*max(abs(area),.000001)-gradient);
}
