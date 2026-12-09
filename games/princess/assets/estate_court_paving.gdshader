shader_type spatial;
render_mode world_vertex_coords;

uniform sampler2D aggregate : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec2 block_size = vec2(1.16,.92);
uniform vec3 stone_tint = vec3(1.0);
uniform float relief_strength : hint_range(0.0,.04) = 0.0;
uniform float weathering : hint_range(0.0,1.0) = 0.0;
varying vec3 site;

vec2 stone_seed(vec2 p) {
	return fract(sin(vec2(dot(p,vec2(97.6,43.9)),dot(p,vec2(37.1,113.8))))*4371.12);
}

void vertex() {
	site = VERTEX;
}

void fragment() {
	vec3 grit = texture(aggregate,site.xz*.48).rgb;
	vec2 chipped_edge = (grit.rg-.5)*relief_strength;
	vec3 wear = grit;
	if (weathering > 0.0) {
		wear = texture(aggregate,site.xz*vec2(.94,1.21)+vec2(.62,.38)).rgb;
		chipped_edge += (vec2(wear.r,grit.b)-.5)*(.23*weathering);
	}
	vec2 plan = (site.xz+vec2(site.y*.23,0.0))/block_size+chipped_edge;
	vec2 cell = floor(plan);
	vec2 local = fract(plan);
	float front = 10.0;
	float back = 10.0;
	float third = 10.0;
	float hue = 0.0;
	for (int j=-1;j<=1;j++) {
		for (int i=-1;i<=1;i++) {
			vec2 grid = vec2(float(i),float(j));
			vec2 random = stone_seed(cell+grid);
			vec2 span = grid+.5+(random-.5)*(.60+.16*weathering)-local;
			float distance_to_stone = dot(span,span);
			if (distance_to_stone<front) {
				third = back;
				back = front;
				front = distance_to_stone;
				hue = random.y;
			} else if (distance_to_stone<back) {
				third = back;
				back = distance_to_stone;
			} else {
				third = min(third,distance_to_stone);
			}
		}
	}
	float rough = dot(grit,vec3(.26,.57,.17));
	float seam = back-front+(rough-.5)*.022;
	float footprint = max(fwidth(plan.x),fwidth(plan.y));
	float corner = 1.0-smoothstep(.045,.25,third-front);
	seam -= corner*.042*weathering;
	float mortar = 1.0-smoothstep(.012,.061+min(footprint,.092)*.31,seam);
	vec3 cool = vec3(.43,.45,.47);
	vec3 warm = vec3(.69,.63,.52);
	vec3 pigment = mix(cool,warm,.36+hue*.54)*mix(.83,1.07,rough);
	float moss = smoothstep(.57,.78,stone_seed(floor(site.xz*.62)).x)
		* smoothstep(.017,.046,seam)*(1.0-smoothstep(.05,.091,seam));
	ALBEDO = mix(pigment,vec3(.33,.32,.27),mortar*.57);
	ALBEDO = mix(ALBEDO,vec3(.30,.39,.22),moss*.45);
	if (weathering > 0.0) {
		float abrasion = dot(wear,vec3(.27,.56,.17));
		float mottling = smoothstep(.34,.66,abrasion*.70+rough*.30);
		float scaled_detail = 1.0-smoothstep(.10,.57,footprint);
		float flake = smoothstep(.49,.77,abrasion)*scaled_detail;
		float worn_rim = smoothstep(.031,.070,seam)*(1.0-smoothstep(.12,.21,seam));
		float vegetation = smoothstep(.42,.70,rough*.65+abrasion*.35);
		float rooted_moss = (1.0-smoothstep(.023,.078,seam))*vegetation;
		vec3 patina = pigment*mix(.78,1.23,mottling)+vec3(.019,.026,.034)*flake;
		patina += vec3(.043,.053,.064)*worn_rim*mix(.30,1.0,mottling);
		patina = mix(patina,mix(vec3(.21,.216,.181),vec3(.29,.39,.21),rooted_moss),mortar*.79);
		ALBEDO = mix(ALBEDO,patina,weathering);
	}
	ALBEDO *= stone_tint;
	if (relief_strength > 0.0) {
		float bump_fade = 1.0-smoothstep(.054,.23,footprint);
		float height = (smoothstep(.015,.11,seam)*.75+rough*.19+wear.g*.08*weathering)
			*relief_strength*mix(1.0,bump_fade,weathering);
		vec3 across = cross(dFdy(VERTEX),NORMAL);
		vec3 along = cross(NORMAL,dFdx(VERTEX));
		float area = dot(dFdx(VERTEX),across);
		vec3 gradient = (across*dFdx(height)+along*dFdy(height))*sign(area);
		NORMAL = normalize(NORMAL*max(abs(area),.000001)-gradient);
	}
	ROUGHNESS = .88;
	SPECULAR = .17;
}
