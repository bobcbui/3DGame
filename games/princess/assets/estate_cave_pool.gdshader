shader_type spatial;
render_mode world_vertex_coords, cull_disabled, depth_draw_never;

uniform vec4 current : source_color = vec4(0.055,0.30,0.33,1.0);
uniform sampler2D field : filter_linear, repeat_disable;
uniform vec2 field_start;
uniform vec2 field_span;
uniform float surface_height;
varying vec2 world_at;

void vertex() {
	world_at = VERTEX.xz;
}

void fragment() {
	vec2 resolution = vec2(textureSize(field, 0));
	vec2 uv = (world_at - field_start) / field_span;
	uv = (uv * (resolution - 1.0) + 0.5) / resolution;
	vec2 bed = texture(field, uv).rg;
	float depth = surface_height - dot(bed, vec2(65280.0, 255.0)) / 1250.0 + 7.0;
	float coverage = smoothstep(-0.045, 0.18, depth);
	float shallow = 1.0 - smoothstep(0.0, 2.05, depth);
	float eddy = sin(dot(world_at, vec2(1.27, 1.81)) + sin(world_at.y * 0.45 + TIME * 0.52) * 0.54 - TIME * 1.85);
	float fringe = sin(dot(world_at, vec2(1.65, -2.71)) + TIME * 1.18 + sin(world_at.x * 0.54 + eddy * 0.41));
	float ripples = smoothstep(0.42, 1.27, eddy * 0.73 + fringe * 0.72);
	float glints = smoothstep(0.82, 1.38, eddy * 0.64 - fringe * 0.76);
	vec3 waves = vec3(eddy * 0.039 + fringe * 0.027, 1.0, fringe * 0.052 - eddy * 0.033);
	NORMAL = normalize(mat3(VIEW_MATRIX) * waves);
	float grazing = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.3);
	vec3 tint = mix(current.rgb, vec3(0.10, 0.48, 0.39), shallow * 0.64);
	ALBEDO = mix(tint, vec3(0.26, 0.55, 0.59), grazing * 0.22 + ripples * 0.09);
	EMISSION = vec3(0.085, 0.34, 0.40) * (0.043 + ripples * (0.067 + 0.16 * shallow) + glints * 0.081 * grazing);
	ALPHA = coverage * mix(0.72 - shallow * 0.30, 0.96, grazing);
	ROUGHNESS = 0.31;
	SPECULAR = 0.48;
}
