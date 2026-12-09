shader_type spatial;

uniform bool silver_birch = false;
uniform vec3 oak_tint = vec3(1.0);
uniform float oak_fill = 0.0;

float grain_hash(vec2 at) {
	at = fract(at * vec2(0.128, 0.115));
	at += dot(at, at.yx + 31.13);
	return fract(at.x * at.y);
}

float grain(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f *= f * (3.0 - 2.0 * f);
	return mix(mix(grain_hash(i), grain_hash(i + vec2(1,0)), f.x),
		mix(grain_hash(i + vec2(0,1)), grain_hash(i + 1.0), f.x), f.y);
}

void fragment() {
	vec2 bark_uv = UV;
	float scroll = grain(bark_uv * vec2(17.0, 0.87));
	float curl = grain(vec2(bark_uv.x * 33.0 + scroll * 2.21, bark_uv.y * 0.72));
	float ridge = 0.5 + 0.5 * sin(bark_uv.x * 201.0619 + curl * 5.3 + scroll * 3.6);
	float fibers = grain(vec2(bark_uv.x * 142.0 + curl * 7.0, bark_uv.y * 1.36));
	float age = grain(bark_uv * vec2(7.0, 0.55));
	float occluded = smoothstep(0.05, 0.38, ridge + fibers * 0.12);
	vec3 oak = mix(vec3(0.212, 0.151, 0.102), vec3(0.390, 0.300, 0.197), age * 0.62 + curl * 0.38);
	oak *= 0.67 + occluded * 0.28 + fibers * 0.12;
	float scars = smoothstep(0.50, 0.83, grain(vec2(bark_uv.x * 16.0, bark_uv.y * 32.0 + curl * 0.73)))
		* smoothstep(0.43, 0.79, grain(bark_uv * vec2(9.0, 6.0)));
	vec3 birch = mix(vec3(0.62, 0.64, 0.55), vec3(0.83, 0.80, 0.70), 0.62 * age + 0.38 * curl);
	birch *= 1.0 - scars * 0.48;
	ALBEDO = silver_birch ? birch : oak*oak_tint;
	EMISSION = silver_birch ? vec3(0.0) : oak*vec3(.61,.87,1.08)*oak_fill;
	AO = silver_birch ? 0.99 - scars * 0.18 : 0.83 + occluded * 0.15;
	ROUGHNESS = silver_birch ? 0.91 : 0.88 + curl * 0.09;
	SPECULAR = 0.14;
}
