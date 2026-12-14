shader_type spatial;
render_mode world_vertex_coords, cull_disabled, specular_disabled;
#include "res://engine/rendering/landscape/meadow_wind.gdshaderinc"
#include "res://games/princess/assets/meadow_palette.gdshaderinc"

uniform float cell_width;
uniform bool has_edits = false;
uniform sampler2D edits : hint_default_black, filter_nearest, repeat_disable;
uniform vec2 edit_origin;
uniform vec2 footsteps;
uniform sampler2D roads : hint_default_black, filter_linear, repeat_disable;
uniform vec4 road_bounds = vec4(0.,0.,1.,1.);
varying vec3 paint;
varying vec3 up;

void vertex() {
	vec3 center = MODEL_MATRIX[3].xyz;
	vec2 offset = (mat3(MODEL_MATRIX) * vec3(UV2.x,0.,UV2.y)).xz;
	vec2 root = center.xz + offset;
	vec2 f = offset / cell_width + .5;
	// Match the exact triangle under this plant, including its slope.
	float diagonal = 1. - f.x - f.y;
	vec4 weights = vec4(max(diagonal,0.),min(f.x,1.-f.y),min(f.y,1.-f.x),max(-diagonal,0.));
	vec4 h = INSTANCE_CUSTOM;
	vec2 slope = (diagonal >= 0. ? h.yz-h.xx : h.ww-h.zy) / cell_width;
	float soil = dot(weights,COLOR);
	vec3 origin = vec3(root.x,center.y+dot(weights,h),root.y);
	vec3 stem = VERTEX-center;
	stem.xz -= offset;
	float reach = distance(root,footsteps);
	float variation = grain_hash(root).x;
	bool far_layer = UV.x > 2.5 && UV.x < 3.5;
	bool flower = UV.x > 3.5;
	float fade = far_layer ? 1.-smoothstep(18.+variation*4.,32.,reach)
		: 1.-smoothstep(6.+variation*2.,11.9,reach);
	float patch = pasture_noise(root*.56);
	vec2 road_uv = (root - road_bounds.xy) / road_bounds.zw;
	if (all(greaterThanEqual(road_uv,vec2(0.))) && all(lessThan(road_uv,vec2(1.)))) {
		float paving = textureLod(roads,road_uv,0.).r;
		soil *= 1.-smoothstep(.22,.62,paving+(patch-.5)*.18);
	}
	if (has_edits) {
		vec2 local_uv = (root-edit_origin)/96.;
		if (all(greaterThanEqual(local_uv,vec2(0.))) && all(lessThan(local_uv,vec2(1.)))) {
			soil *= 1.-textureLod(edits,local_uv,0.).r;
		}
	}
	float growth = (.66+.61*patch) * smoothstep(.19,.79,soil);
	float lightness = pasture_light(root) + (variation-.5)*.15 + (patch-.5)*.16;
	if (flower) {
		fade *= smoothstep(.49,.72,patch + variation*.12) * smoothstep(.53,.84,soil);
		growth *= 1.28;
	}
	if (far_layer) stem.xz *= 1. + .46*smoothstep(10.,20.,reach);
	float tip = UV.y * UV.y;
	float gust = meadow_gust(root,TIME);
	float press = 1. - smoothstep(.14,.64,reach);
	float height = stem.y * growth;
	stem.y = height + dot(stem.xz,slope);
	stem.xz -= slope * height * .56;
	stem.xz += tip * (vec2(.89,.46) * height * (.14+.36*gust) + (root-footsteps)*press*.65);
	stem.y -= max(0.,height) * (.75*press+.085*gust*gust);
	VERTEX = origin + stem * fade * smoothstep(.0,.3,growth);
	up = mat3(VIEW_MATRIX) * normalize(vec3(-slope.x*.63,1.,-slope.y*.63));
	paint = meadow_color(lightness);
	paint = mix(vec3(.66,.68,.32),paint,smoothstep(.37,.89,soil));
	paint *= mix(vec3(.48,.63,.74),vec3(1.12,1.11,1.),UV.y);
	paint += vec3(.095,.061,.018)*tip*(.65+.5*gust);
	if (UV.x > 4.5) {
		float group = pasture_noise(root*.165+vec2(23.45,62.83));
		paint = group < .43 ? vec3(.53,.53,1.) : (group > .64 ? vec3(1.,.57,.49) : vec3(1.,.98,.82));
		if (UV.x > 5.5) paint = vec3(1.,.66,.09);
	}
}

void fragment() {
	NORMAL = normalize(up);
	ALBEDO = pigment(paint);
	ROUGHNESS = 1.;
}

void light() {
	float lit = smoothstep(-.14,.81,dot(NORMAL,LIGHT));
	DIFFUSE_LIGHT += mix(vec3(.24,.36,.48),vec3(1.),lit) * LIGHT_COLOR * ATTENUATION * .63 / PI;
}
