shader_type spatial;
render_mode cull_disabled, specular_disabled, world_vertex_coords;
#include "res://assets/meadow_wind.gdshaderinc"

varying float tip;
varying float patch_tone;
varying float gust;
uniform vec4 root_tint : source_color = vec4(0.37, 0.55, 0.32, 1.0);
uniform vec4 blade_tint : source_color = vec4(0.62, 0.75, 0.38, 1.0);

void vertex() {
	tip = UV.y;
	vec2 field = VERTEX.xz;
	gust = meadow_gust(field, TIME);
	float flex = tip * tip * (0.024 + 0.067 * gust);
	VERTEX.xz += vec2(0.87, 0.49) * flex;
	patch_tone = sin(field.x * 0.68 + sin(field.y * 0.36)) * cos(field.y * 0.43);
}
void fragment() {
	float lightness = clamp(0.14 + tip * 0.62 + patch_tone * 0.13 + gust * tip * 0.09, 0.0, 1.0);
	ALBEDO = mix(root_tint.rgb, blade_tint.rgb, lightness) * mix(vec3(1.0), COLOR.rgb, 0.20);
	NORMAL = normalize(mat3(VIEW_MATRIX) * vec3(0.03, 1.0, 0.06));
	ROUGHNESS = 1.0;
}
