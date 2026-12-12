shader_type spatial;
render_mode unshaded, world_vertex_coords, cull_disabled;
#include "res://games/princess/assets/meadow_palette.gdshaderinc"

uniform float daylight = 1.;
varying vec2 local;

void vertex() {
	local = VERTEX.xz - MODEL_MATRIX[3].xz;
}

void fragment() {
	float distance_to_pool = length((local+vec2(0.,2.1*sin(local.x*.33)))/vec2(23.,9.5));
	if (distance_to_pool>.99) discard;
	float wave = pasture_noise(local*vec2(1.4,4.)+vec2(TIME*.18,TIME*.55));
	float eddy = pasture_noise(local*.69+wave*.19+vec2(-TIME*.07,TIME*.1));
	float edge = smoothstep(.38,.74,distance_to_pool+eddy*.16);
	vec3 tint = mix(vec3(.045,.46,.56),vec3(.29,.77,.68),edge);
	tint += vec3(.39,.44,.34)*smoothstep(.66,.95,wave+.19*eddy);
	tint += vec3(.56,.60,.58)*smoothstep(.75,.91,distance_to_pool+.20*wave);
	ALBEDO = pigment(tint*mix(vec3(.20,.34,.51),vec3(1.),daylight));
}
