shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "res://games/cultivation/assets/meadow_wind.gdshaderinc"
#include "res://games/princess/assets/meadow_palette.gdshaderinc"

uniform float cell_width;
varying vec3 tint;

void vertex() {
	vec2 offset = (mat3(MODEL_MATRIX) * vec3(UV2.x,0.,UV2.y)).xz;
	vec2 root = MODEL_MATRIX[3].xz + offset;
	vec2 f = offset/cell_width + .5;
	// Same diagonal and barycentric weights as Geo.floor_at. All vertices of a
	// blade use the same root even on a steep or wind-swept patch.
	float diagonal = 1. - f.x - f.y;
	vec4 weights = vec4(max(diagonal,0.),min(f.x,1.-f.y),min(f.y,1.-f.x),max(-diagonal,0.));
	float distance_fade = 1. - smoothstep(11.,24.,distance(root,CAMERA_POSITION_WORLD.xz));
	float sunlight = pasture_light(root);
	float coverage = smoothstep(.34,.86,dot(weights,COLOR)) * distance_fade;
	float gust = meadow_gust(root,TIME);
	float tip = UV.y;
	float height = VERTEX.y * (.62 + .64*sunlight);
	VERTEX.xz = mix(UV2,VERTEX.xz,sqrt(coverage));
	VERTEX.y = dot(weights,INSTANCE_CUSTOM) + height*coverage - .018;
	vec3 wind = vec3(.87,0.,.49) * tip * coverage * height * (.14 + .32*gust);
	VERTEX += wind * mat3(MODEL_MATRIX);
	vec3 pigment = pasture_paint(.13 + .62*sunlight + .17*tip*distance_fade);
	tint = pigment * (.72 + .29*tip + .04*gust*tip + .04*UV.x);
}

void fragment() {
	NORMAL = normalize(mat3(VIEW_MATRIX) * vec3(.02,1.,.04));
	ALBEDO = tint;
	ROUGHNESS = 1.;
}
