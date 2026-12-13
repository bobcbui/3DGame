shader_type spatial;
render_mode cull_disabled, specular_disabled, world_vertex_coords;
#include "res://engine/rendering/landscape/meadow_wind.gdshaderinc"
#include "res://games/cultivation/assets/meadow_light.gdshaderinc"

varying float tip;
varying float patch_tone;
varying float gust;
uniform vec4 root_tint : source_color = vec4(0.32, 0.51, 0.37, 1.0);
uniform vec4 blade_tint : source_color = vec4(0.71, 0.78, 0.45, 1.0);
uniform sampler2D ground_trails : hint_default_black, filter_linear, repeat_disable;
uniform bool has_ground_trails = false;
uniform float trail_origin = -96.0;
uniform float trail_span = 192.0;

void vertex() {
	tip = UV.y;
	vec2 field = VERTEX.xz;
	gust = meadow_gust(field, TIME);
	float flex = tip * tip * (0.025 + 0.085 * gust);
	VERTEX.xz += vec2(0.87, 0.49) * flex;
	if (has_ground_trails) {
		vec3 root = MODEL_MATRIX[3].xyz;
		float cover = textureLod(ground_trails, (root.xz - vec2(trail_origin)) / trail_span, 0.0).r;
		VERTEX = mix(root, VERTEX, 1.0 - smoothstep(0.24, 0.70, cover));
	}
	patch_tone = sin(field.x * 0.68 + sin(field.y * 0.36)) * cos(field.y * 0.43);
}
void fragment() {
	float lightness = clamp(0.08 + tip * (0.43 + 0.21 * smoothstep(-0.2, 0.83, patch_tone)) + patch_tone * 0.12 + gust * tip * 0.05, 0.0, 1.0);
	meadow_cover = 1.0;
	snow_cover = 0.0;
	float fold = smoothstep(0.42,0.66,UV.x) * smoothstep(0.10,0.65,tip);
	vec3 base = mix(root_tint.rgb, blade_tint.rgb, lightness) * mix(vec3(1.0), COLOR.rgb, 0.18);
	base *= mix(vec3(0.94,0.99,1.00),vec3(1.10,1.035,0.96),fold);
	ALBEDO = meadow_skylight(base, meadow_cover);
	NORMAL = normalize(mat3(VIEW_MATRIX) * vec3(0.03, 1.0, 0.06));
	ROUGHNESS = 1.0;
}
