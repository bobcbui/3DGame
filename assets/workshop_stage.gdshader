shader_type canvas_item;

float grain(vec2 p) {
	return fract(sin(dot(p, vec2(57.4, 16.7))) * 9721.31);
}

void fragment() {
	vec2 uv = UV;
	float aspect = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 center = (uv - vec2(0.51, 0.49)) * vec2(1.20, 1.0);
	float r = length(center);
	vec3 shade = mix(vec3(0.055, 0.094, 0.11), vec3(0.18, 0.28, 0.25), exp(-r * r * 7.9));
	shade += vec3(0.054, 0.049, 0.035) * exp(-length((uv - vec2(0.85, 0.12)) * vec2(3.4, 3.0)));
	float radius = length((uv - vec2(0.50, 0.47)) * vec2(1.24, 1.0));
	float ring = 1.0 - smoothstep(0.0010, 0.0038, abs(radius - 0.36));
	float fine_ring = 1.0 - smoothstep(0.0010, 0.0033, abs(radius - 0.395));
	float axis = 1.0 - smoothstep(0.0005, 0.0018, abs(uv.x - 0.50));
	float feather = smoothstep(0.18, 0.32, uv.y) * (1.0 - smoothstep(0.70, 0.85, uv.y));
	shade += vec3(0.33, 0.46, 0.38) * (ring * 0.16 + fine_ring * 0.065 + axis * feather * 0.05);
	float floor_light = exp(-length((uv - vec2(0.48, 0.87)) * vec2(2.8, 17.0)) * 2.2);
	shade += vec3(0.11, 0.14, 0.10) * floor_light;
	shade += (grain(floor(UV * vec2(880.0, 880.0 / max(aspect, 1.0)))) - 0.5) * 0.012;
	COLOR = vec4(shade, 1.0);
}
