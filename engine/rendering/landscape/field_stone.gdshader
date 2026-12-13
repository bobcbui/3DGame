shader_type spatial;

uniform sampler2D stone_paint : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float lichen = 0.0;
uniform bool warm_shingle = false;
uniform bool spring_ledge = false;
varying vec2 bank_xz;
uniform float polish = 0.0;
varying vec3 stone_point;
varying vec3 stone_normal;
varying float alpine_height;
varying vec3 exposed_normal;

void vertex() {
	bank_xz = (MODEL_MATRIX*vec4(VERTEX,1.0)).xz;
	stone_point = VERTEX;
	stone_normal = NORMAL;
	alpine_height = (MODEL_MATRIX*vec4(VERTEX,1.0)).y;
	exposed_normal = MODEL_NORMAL_MATRIX*NORMAL;
}

void fragment() {
	vec3 p = stone_point;
	vec3 n = normalize(stone_normal);
	vec3 w = pow(abs(n), vec3(4.0));
	w /= max(dot(w,vec3(1.0)),.001);
	vec3 brush = texture(stone_paint,p.zy*vec2(.53,-.60)).rgb*w.x
			+ texture(stone_paint,p.xz*.58).rgb*w.y
			+ texture(stone_paint,p.xy*vec2(.53,-.60)).rgb*w.z;
	float value = dot(brush,vec3(.28,.58,.14));
	float top = smoothstep(.18,.85,n.y);
	vec3 glaze = mix(vec3(.84,.93,1.01),vec3(1.08,1.045,.93),top);
	vec3 base = COLOR.rgb * glaze * (.78+.53*value);
	if (warm_shingle) { base = mix(base, vec3(.55,.40,.27)*(.75+.65*value), .70); }
	float patch = sin(p.x*5.1+p.z*3.8) + .62*cos(p.z*6.7-p.y*3.2) + 2.6*(value-.50);
	float moss = lichen * top * smoothstep(.0,.80,patch);
	ALBEDO = mix(base,base*vec3(.72,.90,.54),moss*.82) * mix(1.0,.89,polish);
	ALBEDO *= mix(1.0,0.84,top);
	float frost = smoothstep(76.,91.,alpine_height);
	vec3 face = normalize(exposed_normal);
	float cap = smoothstep(.40,.88,face.y+.12*face.x+.10*patch)*frost;
	ALBEDO = mix(ALBEDO,vec3(.58,.66,.71)*(.90+.15*value),cap);
	ROUGHNESS = mix(0.94, 0.66, polish);
	if (spring_ledge) {
		float wet=(1.0-smoothstep(1.,6.,distance(bank_xz,vec2(-92.3,-200.5))))*(1.0-smoothstep(55.,66.,alpine_height));
		ALBEDO *= mix(vec3(1.),vec3(.56,.73,.72),wet);
		ALBEDO=mix(ALBEDO,vec3(.13,.25,.13),wet*top*smoothstep(.1,1.3,patch)*.65);
		ROUGHNESS=mix(ROUGHNESS,.41,wet);
	}
	SPECULAR = mix(0.14, 0.27, polish);
}
