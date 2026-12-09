shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;

uniform float density = 0.85;
uniform float offset = 0.0;

float sky_cell(vec2 p) {
	p = fract(p * vec2(0.0937,0.1173));
	p += dot(p,p.yx + 21.53);
	return fract(p.x * p.y);
}

float billow(vec2 p) {
	vec2 cell = floor(p);
	vec2 d = fract(p);
	d *= d * (3.0 - 2.0 * d);
	return mix(mix(sky_cell(cell),sky_cell(cell+vec2(1,0)),d.x),
		mix(sky_cell(cell+vec2(0,1)),sky_cell(cell+vec2(1,1)),d.x),d.y);
}

void fragment() {
	vec2 drift = vec2(TIME * 0.017, TIME * -0.011) + vec2(offset,offset*0.36);
	vec2 p = UV * vec2(16.0,6.5) + drift;
	float swell = billow(p * 0.54) * 0.53 + billow(p * 1.41) * 0.31 + billow(p * 3.03) * 0.16;
	float cloud = smoothstep(0.32,0.66,swell);
	float fade = 1.0 - smoothstep(0.67,1.0,length((UV - 0.5) * 2.0));
	ALBEDO = mix(vec3(0.63,0.76,0.83),vec3(0.93,0.95,0.92),cloud);
	EMISSION = ALBEDO * 0.18;
	ALPHA = cloud * fade * density;
	ROUGHNESS = 0.96;
	SPECULAR = 0.0;
}
