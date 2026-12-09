shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform float daylight = 1.0;
uniform vec3 sun_direction = vec3(.34,.86,.38);
uniform vec3 moon_direction = vec3(.86,.35,.37);
uniform float density = .31;
uniform float plume_phase = 0.0;
uniform float drift_haze = 0.0;

#include "res://games/princess/assets/estate_atlas_water_shading.gdshaderinc"

void fragment() {
	vec2 silhouette = (UV-.5)*2.0;
	float wind = TIME*.10;
	vec2 plume = vec2(UV.x*5.8-wind,UV.y*4.3-wind*1.42)+plume_phase;
	float swell = atlas_ripple_noise(plume);
	float air = atlas_ripple_noise(plume*2.13+vec2(swell*.9,-1.2));
	float cloud = smoothstep(.24,.79,swell*.64+air*.36);
	float bank = 1.0-smoothstep(.31,1.0,length(silhouette*vec2(1.03,1.0)));
	float footing = smoothstep(0.0,.22,UV.y)*(1.0-smoothstep(.55,1.0,UV.y));
	float moon_fill = mix(.69,1.0,smoothstep(.05,.35,moon_direction.y));
	float sun_fill = mix(.82,1.0,smoothstep(.03,.55,sun_direction.y));
	vec3 moon_mist = mix(vec3(.42,.62,.82),vec3(.24,.48,.72),drift_haze);
	vec3 sun_mist = mix(vec3(.76,.89,.96),vec3(.64,.79,.86),drift_haze);
	ALBEDO = mix(moon_mist*moon_fill,sun_mist*sun_fill,daylight);
	ALPHA = bank*footing*cloud*density;
}
