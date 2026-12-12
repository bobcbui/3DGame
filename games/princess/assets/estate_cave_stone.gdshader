shader_type spatial;
render_mode world_vertex_coords, cull_disabled;

uniform sampler2D stone_grain : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 palette : source_color = vec4(0.37,0.44,0.48,1.0);
uniform bool outdoors = false;
uniform float wall = 0.0;
varying vec3 world_at;
varying vec3 rock_normal;

float cave_noise(vec3 p) {
	vec3 cell = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 seeds = dot(cell, vec3(21.51,69.62,14.22)) + vec4(0.0,21.51,69.62,91.13);
	vec4 low = fract(sin(seeds)*15143.479);
	vec4 high = fract(sin(seeds + 14.22)*15143.479);
	return mix(mix(mix(low.x,low.y,f.x),mix(low.z,low.w,f.x),f.y),mix(mix(high.x,high.y,f.x),mix(high.z,high.w,f.x),f.y),f.z);
}

void vertex() {
	world_at = VERTEX;
	rock_normal = NORMAL;
}

void fragment() {
	vec3 rock_weights = abs(normalize(rock_normal));
	rock_weights *= rock_weights;
	rock_weights /= dot(rock_weights,vec3(1.0));
	vec3 land = world_at+vec3(0.0,192.0,0.0);
	vec3 grain = texture(stone_grain, land.zy*0.29).rgb*rock_weights.x
		+ texture(stone_grain,land.xz*0.31).rgb*rock_weights.y
		+ texture(stone_grain,land.xy*0.29).rgb*rock_weights.z;
	float swell = cave_noise(land*0.25);
	float seam = smoothstep(0.64,0.94,fract((land.y + 0.13*land.z)*0.43 + swell*1.04));
	float ochre = cave_noise(land*0.046);
	float lichen = smoothstep(0.61,0.86,swell) * smoothstep(0.31,0.69,ochre);
	vec3 paint = palette.rgb * mix(0.88,1.16,swell);
	paint = mix(paint,vec3(0.235,0.205,0.154),ochre*wall*0.38);
	paint = mix(paint,vec3(0.151,0.196,0.109),lichen*0.31);
	ALBEDO = paint * (0.67+grain*0.84) * (1.0-seam*wall*0.13);
	if (outdoors) {
		float cracks = smoothstep(.425,.482,abs(fract(land.y*.81+land.z*.19+swell*.82)-.5));
		float moss = smoothstep(.37,.87,rock_normal.y + (swell-.53)*.49);
		float damp = 1.-smoothstep(.4,2.1,world_at.y+ochre*.5);
		vec3 slate = ALBEDO*vec3(.50,.55,.62)*(.8+.38*ochre);
		slate *= 1.-.18*cracks-.18*seam;
		slate = mix(slate,vec3(.09,.20,.11),damp*.45);
		ALBEDO = mix(slate,vec3(.13,.23,.059)*(.72+.6*grain.g),moss*.83);
		ROUGHNESS = .91-.20*damp;
		SPECULAR = .18;
	} else {
		// Cool damp limestone picks up amber lamplight along its seams.
		float basin = smoothstep(.27,.76,swell*.64+ochre*.36);
		float wet = mix(.21,.93,basin)*(1.-wall*.62);
		float mineral = smoothstep(.77,.92,swell)*(1.-seam);
		ALBEDO *= mix(vec3(.68,.79,.91),vec3(.32,.45,.60),wet);
		ALBEDO += mineral*vec3(.04,.052,.073);
		ROUGHNESS = mix(.78,.24,wet);
		SPECULAR = mix(.25,.61,wet);
	}
}
