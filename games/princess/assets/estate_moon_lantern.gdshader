shader_type spatial;
render_mode cull_disabled;

uniform float flame_strength : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 uv = UV;
	float margin = min(min(uv.x,1.0-uv.x),min(uv.y,1.0-uv.y));
	float glass = smoothstep(.014,.15,margin);
	float wick = sin(TIME*1.89)*.021+sin(TIME*4.16)*.010;
	vec2 ember_at = (uv-vec2(.50+wick,.42))*vec2(2.53,1.60);
	float ember = exp(-dot(ember_at,ember_at)*7.2);
	float reflected_heat = pow(glass,.35)*exp(-abs(uv.y-.42)*1.54);
	vec3 daylight = mix(vec3(.115,.069,.038),vec3(.39,.248,.127),glass);
	ALBEDO = daylight * (1.0-flame_strength*.29);
	EMISSION = flame_strength * (vec3(.97,.365,.098)*reflected_heat+vec3(1.35,.944,.49)*ember);
	ROUGHNESS = mix(.38,.58,glass);
	SPECULAR = .25;
}
