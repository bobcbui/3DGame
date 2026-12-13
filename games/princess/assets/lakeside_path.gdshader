shader_type spatial;
render_mode world_vertex_coords;

#include "res://games/princess/assets/lakeside_flagstones.gdshaderinc"

varying vec2 road_position;
uniform vec4 lane_join = vec4(0.0);
uniform sampler2D soil_detail : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D meadow_detail : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 verge_tint : source_color = vec4(0.39, 0.47, 0.31, 1.0);

float hash_cell(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.345);
	return fract(p.x * p.y);
}

float soil_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash_cell(cell);
	float b = hash_cell(cell + vec2(1.0, 0.0));
	float c = hash_cell(cell + vec2(0.0, 1.0));
	float d = hash_cell(cell + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	road_position = VERTEX.xz;
}

void fragment() {
	float broad = soil_noise(road_position * 0.075);
	float wear = soil_noise(road_position * 0.31 + vec2(29.0, 17.0));
	float pebble_field = soil_noise(road_position * 2.2 + vec2(21.0, 8.0));
	// Use the same compacted-earth detail scale as the surrounding trail terrain.
	vec3 earth_detail = texture(soil_detail, road_position * 0.315).rgb;
	float grain = dot(earth_detail, vec3(0.30, 0.56, 0.14));
	vec3 meadow_texture = texture(meadow_detail, road_position * 0.061).rgb;
	float meadow_variation = soil_noise(road_position * 0.071 + vec2(7.0, 19.0));
	float earth_path = smoothstep(0.02, 0.15, COLOR.r - COLOR.b);
	float pebbles = smoothstep(0.68, 0.90, pebble_field);
	float edge = smoothstep(0.0, 1.0, abs(COLOR.a * 2.0 - 1.0));
	// Merge the earth shoulder into the generated meadow lane at its mouth.
	vec2 lane = lane_join.zw - lane_join.xy;
	if (dot(lane,lane) > .01) {
		vec2 r = road_position - lane_join.xy;
		vec2 delta = r - lane * clamp(dot(r,lane) / dot(lane,lane), 0., 1.);
		edge *= smoothstep(1.85, 3.6, length(delta));
	}
	float edge_wear = soil_noise(road_position * 0.42 + vec2(11.0, 37.0));
	// Keep the trail warm and sunlit, with the authored earth texture adding detail
	// instead of overpowering the hand-painted path color.
	vec3 soil_base = mix(COLOR.rgb, earth_detail, earth_path * 0.34);
	vec3 soil = soil_base * (0.98 + (broad - 0.5) * 0.20 + (wear - 0.5) * 0.10 + (grain - 0.5) * 0.13);
	vec3 grit = soil * mix(vec3(0.76, 0.74, 0.68), vec3(1.08, 1.04, 0.93), grain);
	vec3 path = mix(soil, grit, pebbles * 0.27);
	vec3 worn_edge = path * mix(vec3(0.90, 0.87, 0.78), vec3(1.02, 0.98, 0.87), edge_wear);
	vec3 meadow_palette = meadow_texture * vec3(1.02, 1.02, 0.99);
	float meadow_luma = dot(meadow_palette, vec3(0.29, 0.57, 0.14));
	meadow_palette = mix(vec3(meadow_luma), meadow_palette, 0.88);
	vec3 shoulder_base = mix(verge_tint.rgb, meadow_palette, 0.40);
	vec3 shoulder = shoulder_base * (0.97 + (broad - 0.5) * 0.07 + (meadow_variation - 0.5) * 0.08 + (grain - 0.5) * 0.035);
	vec3 edge_soil = mix(path, worn_edge, 0.46);
	ALBEDO = paint_gate_flagstones(road_position,mix(edge_soil, shoulder, edge),grain);
	ROUGHNESS = 0.93 + grain * 0.06;
	SPECULAR = 0.05;
}
