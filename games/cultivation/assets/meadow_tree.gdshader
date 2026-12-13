shader_type spatial;
render_mode cull_disabled, specular_disabled, world_vertex_coords;
#include "res://engine/rendering/landscape/meadow_wind.gdshaderinc"

uniform vec3 canopy_tint = vec3(1.0);
uniform float canopy_fill = 0.0;

varying vec3 surface_pos;
varying vec3 paint_normal;
varying float foliage;
void vertex() {
	surface_pos = VERTEX;
	foliage = UV.x;
	float wind = meadow_gust(VERTEX.xz, TIME - VERTEX.y * 0.07);
	float sway = foliage * (0.021 + 0.070 * wind);
	VERTEX.xz += vec2(0.87, 0.49) * sway;
	paint_normal = normalize(NORMAL + vec3(0.0, foliage * 0.35, 0.0));
}
void fragment() {
	vec2 p = surface_pos.xz * 3.8 + surface_pos.y * vec2(0.88, 0.52);
	float brush = sin(p.x + sin(p.y * 0.72)) * cos(p.y + sin(p.x * 0.75));
	float flecks = smoothstep(0.46, 0.72, brush + 0.20 * sin(p.x * 2.2 - p.y * 1.8));
	float wood_grain = cos(surface_pos.x * 45.0 + surface_pos.z * 29.0 + 0.8 * sin(surface_pos.y * 3.2));
	float bark = 0.98 - smoothstep(0.55, 0.98, wood_grain) * 0.09;
	float upward = smoothstep(-0.25,0.75,normalize(paint_normal).y + 0.15*brush);
	vec3 crown = mix(vec3(0.72,0.91,0.95),vec3(1.10,1.07,0.86),upward);
	crown *= 0.94 + 0.12 * flecks + 0.04 * brush;
	float leaf = smoothstep(0.12,0.60,foliage);
	float fringe = smoothstep(.85,.98,foliage);
	crown *= mix(vec3(.81,.88,.82),vec3(.67,.80,.70),fringe);
	ALBEDO = COLOR.rgb * mix(vec3(bark), crown * canopy_tint, leaf);
	EMISSION = ALBEDO * vec3(.61,.84,1.02) * (canopy_fill * leaf);
	NORMAL = normalize(mat3(VIEW_MATRIX) * paint_normal);
	ROUGHNESS = 1.0;
}
void light() {
	float incidence = dot(NORMAL, LIGHT);
	float shade = mix(max(incidence, 0.0), 0.18 + 0.70 * smoothstep(-0.18, 0.47, incidence), smoothstep(0.1, 0.5, foliage));
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * shade / PI;
}
