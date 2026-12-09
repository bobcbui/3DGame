shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform float daylight = 1.0;
uniform vec3 sun_direction = vec3(.34,.86,.38);
uniform vec3 moon_direction = vec3(.86,.35,.37);

#include "res://games/princess/assets/estate_atlas_water_shading.gdshaderinc"

void fragment() {
	float span = UV.x;
	float pitch = UV2.x;
	float plunge = UV2.y;
	float motion = UV.y*13.4-TIME*mix(.67,2.0,pitch);
	float fold = atlas_ripple_noise(vec2(span*6.1,motion*.23));
	float drift = (fold-.5)*.053;
	float current = atlas_ripple_noise(vec2((span+drift)*18.0,motion*.62));
	float threads = atlas_ripple_noise(vec2((span+drift*.65)*46.0,motion*.94+current*1.18));
	float streak = smoothstep(.31,.77,current*.56+threads*.44);
	float split = smoothstep(.19,.34,abs(span-.46+drift*.6));
	float surge = smoothstep(.30,.76,atlas_ripple_noise(vec2(span*9.0,motion*.36+6.3)));
	float foam = clamp(.17+.57*streak+.25*surge+(1.0-split)*.11,0.0,1.0);
	float upper_rush = smoothstep(.22,.60,pitch);
	float moon_fill = mix(.70,1.0,smoothstep(.02,.34,moon_direction.y));
	float sun_fill = mix(.86,1.0,smoothstep(.08,.57,sun_direction.y));
	vec3 dark_water = mix(vec3(.243,.437,.638),vec3(.21,.54,.69),daylight);
	vec3 bright_water = mix(vec3(.56,.75,.93)*moon_fill,vec3(.84,.94,.98)*sun_fill,daylight);
	ALBEDO = mix(dark_water,bright_water,min(1.0,foam+upper_rush*.06));
	float spill = abs(span-.5+drift*.37);
	float broken_edge = mix(.020,.065,atlas_ripple_noise(vec2(span*7.4,motion*1.26)));
	float margin = 1.0-smoothstep(.42-broken_edge*.45,.500,spill);
	float upstream = smoothstep(.018,.142,UV.y);
	float submerged = 1.0-pow(plunge,1.38)*.89;
	ALPHA = margin*upstream*submerged*mix(.60,.95,min(1.0,foam+upper_rush*.12));
}
