shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, world_vertex_coords;

uniform float daylight = 1.0;
uniform vec3 sun_direction = vec3(0.34, 0.86, 0.38);
uniform vec3 moon_direction = vec3(0.89, 0.27, 0.37);
uniform vec4 surveyed_river;
uniform float cascade_moonlight : hint_range(0.0,.40) = 0.0;
varying vec3 place;

#include "res://games/princess/assets/estate_atlas_water_shading.gdshaderinc"

void vertex() {
	place = VERTEX;
}

void fragment() {
	float mode = UV2.x;
	float falling = step(0.5, mode) * (1.0 - step(1.5, mode));
	if (mode > 0.5 && (any(lessThan(place.xz, surveyed_river.xy)) || any(greaterThanEqual(place.xz, surveyed_river.zw)))) {
		discard;
	}
	vec2 wind = vec2(UV.x * mix(2.0, 31.0, falling), UV.y * mix(4.0, 7.0, falling) - TIME * mix(0.44, 1.88, falling));
	float ribs = atlas_ripple_noise(wind * vec2(1.0, 0.47));
	float ripples = atlas_ripple_noise(wind * vec2(2.3, 1.5) + vec2(ribs * 1.22, 4.1));
	float foam = smoothstep(0.39, 0.79, ribs * 0.45 + ripples * 0.55);
	float envelope = (1.0 - smoothstep(0.36, 1.0, length(UV * 2.0 - 1.0))) * foam;
	vec2 cell = floor((place.xz - atlas_origin) / atlas_spacing + 0.5);
	ivec2 limits = textureSize(atlas_hydrology, 0) - ivec2(1);
	vec3 water = texelFetch(atlas_hydrology, ivec2(clamp(cell, vec2(0.0), vec2(limits))), 0).rgb;
	float level = dot(water.rg, vec2(256.0, 1.0)) * (255.0 * 0.025) - 128.0;
	envelope *= step(0.009, water.b) * (1.0 - smoothstep(0.7, 2.0, abs(place.y - level)));
	float sheet = smoothstep(0.008, 0.102, UV.x) * (1.0 - smoothstep(0.898, 0.994, UV.x));
	float folds = smoothstep(0.1, 0.81, atlas_ripple_noise(vec2(UV.x * 11.4, UV.y * 1.23 - TIME * 0.41)));
	vec3 deep = vec3(0.18, 0.52, 0.62);
	vec3 whitewater = vec3(0.82, 0.95, 0.97);
	vec3 tint = mix(deep, whitewater, mix(0.85, 0.42 + foam * 0.48, falling));
	tint *= mix(vec3(0.32, 0.45, 0.62), vec3(1.0), daylight);
	tint += vec3(.23,.43,.63)*cascade_moonlight*(1.0-daylight)*falling*(.63+foam*.37);
	if (mode > 1.5) {
		ALBEDO = atlas_water_color(place, CAMERA_POSITION_WORLD, 3.0, daylight, sun_direction, moon_direction, TIME);
		ALPHA = sheet * 0.99;
	} else {
		ALBEDO = tint;
		float curtain = sheet * (0.71 + folds * 0.13 + foam * 0.10) * (1.0-UV2.y*.90);
		ALPHA = mix(envelope * 0.83, curtain, falling);
	}
}
