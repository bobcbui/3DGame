shader_type spatial;
render_mode world_vertex_coords, cull_disabled, specular_disabled;
#include "res://games/princess/island/island_paint.gdshaderinc"
#include "res://engine/rendering/landscape/meadow_wind.gdshaderinc"
uniform vec2 fade_range = vec2(14.,30.);
uniform bool horizontal_press = false;
uniform vec3 footsteps = vec3(0., -100., 0.);
varying vec3 paint;
varying vec3 up;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float gust = meadow_gust(origin.xz, TIME);
	float tip = UV.y * UV.y;
	float height = VERTEX.y - origin.y;
	float fade = 1.0 - smoothstep(fade_range.x + INSTANCE_CUSTOM.g*6.0, fade_range.y, distance(CAMERA_POSITION_WORLD,origin));
	vec3 offset = origin - footsteps;
	float press = 1.0 - smoothstep(.14, .64, horizontal_press ? length(offset.xz) : length(offset));
	VERTEX.xz += tip * (vec2(.89, .46) * height * (.14 + .36 * gust) + offset.xz * press * .65);
	VERTEX.y -= max(0.,height) * (.75 * press + .085 * gust * gust);
	VERTEX = mix(origin, VERTEX, fade);
	up = mat3(VIEW_MATRIX) * normalize(mix(NORMAL,vec3(0.,1.,0.),.37));
	paint = meadow_color(INSTANCE_CUSTOM.r + (INSTANCE_CUSTOM.g-.5)*.18);
	paint *= mix(vec3(.56,.70,.79),vec3(1.12,1.11,1.),UV.y);
	paint += vec3(.095,.061,.018)*tip*(.65+.5*gust);
	if (UV.x > .5) {
		paint = INSTANCE_CUSTOM.a < .39 ? vec3(.75,.72,1.) :
			(INSTANCE_CUSTOM.a > .64 ? vec3(1.,.57,.49) : vec3(1.,.98,.82));
		if (UV.x > 1.5) paint = vec3(1.,.66,.09);
	}
}
void fragment() {
	NORMAL = normalize(up);
	ALBEDO = pigment(paint);
	ROUGHNESS = 1.0;
}
void light() {
	float lit = smoothstep(-.14,.81,dot(NORMAL,LIGHT));
	DIFFUSE_LIGHT += mix(vec3(.24,.36,.48),vec3(1.),lit) * LIGHT_COLOR * ATTENUATION * 0.63 / PI;
}
