shader_type spatial;
render_mode cull_disabled, depth_draw_never;

uniform vec3 soil_tint : source_color = vec3(0.48, 0.36, 0.23);
uniform float rows = 8.0;
uniform float flooded = 0.0;
uniform bool furrows_across = false;

float soil_hash(vec2 p) {
	p = fract(p * vec2(0.127, 0.117));
	p += dot(p, p.yx + 32.83);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f *= f * (3.0 - 2.0 * f);
	return mix(mix(soil_hash(i), soil_hash(i + vec2(1.0, 0.0)), f.x),
		mix(soil_hash(i + vec2(0.0, 1.0)), soil_hash(i + 1.0), f.x), f.y);
}

void fragment() {
	float granules = noise(UV * vec2(104.0, 83.0));
	float earth = noise(UV * vec2(13.0, 17.0) + granules * 0.26);
	float spacing = furrows_across ? UV.y : UV.x;
	float dug = smoothstep(0.12, 0.42, abs(fract(spacing * rows + granules * 0.068) - 0.5));
	vec3 dry = soil_tint * (0.79 + earth * 0.29 + granules * 0.15) * (0.73 + dug * 0.31);
	vec3 wet = mix(dry * 0.66, vec3(0.30, 0.40, 0.36), 0.25 + earth * 0.27);
	vec2 border = min(UV, 1.0 - UV);
	ALBEDO = mix(dry, wet, flooded);
	ALPHA = smoothstep(0.006, 0.062, min(border.x, border.y) + (granules - 0.5) * 0.016);
	ROUGHNESS = mix(0.89, 0.61, flooded);
	SPECULAR = mix(0.19, 0.27, flooded);
}
