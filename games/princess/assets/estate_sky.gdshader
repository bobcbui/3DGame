shader_type sky;
#include "res://engine/rendering/landscape/painted_horizon.gdshaderinc"

uniform float daylight : hint_range(0.0,1.0) = 1.0;
uniform float twilight : hint_range(0.0,1.0) = 0.0;
uniform vec3 sun_direction = vec3(-0.4,0.72,0.56);
uniform vec3 moon_direction = vec3(0.89,0.27,0.37);

float noise_cell(vec2 p) {
	vec3 h = fract(vec3(p.xyx) * vec3(0.1031,0.1030,0.0973));
	h += dot(h,h.yzx+33.33);
	return fract((h.x+h.y)*h.z);
}

float sky_noise(vec2 p,float wrap) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.0-2.0*f);
	vec2 turn = mod(vec2(cell.x,cell.x+1.0),wrap);
	return mix(mix(noise_cell(vec2(turn.x,cell.y)),noise_cell(vec2(turn.y,cell.y)),f.x),
		mix(noise_cell(vec2(turn.x,cell.y+1.0)),noise_cell(vec2(turn.y,cell.y+1.0)),f.x),f.y);
}

float stars(vec3 dir, float elevation) {
	vec2 grid = vec2(atan(dir.x,dir.z)/TAU+0.5,elevation/PI+0.5) * vec2(611.0,306.0);
	vec2 cell = floor(grid);
	float seed = noise_cell(cell);
	vec2 center = 0.16+0.68*vec2(noise_cell(cell+19.0),noise_cell(cell+37.0));
	float point = 1.0-smoothstep(0.013,mix(.06,.10,seed),length(fract(grid)-center));
	return point*smoothstep(0.925,0.999,seed)*smoothstep(0.08,0.32,dir.y);
}

vec3 cloud_layer(vec3 dir,float elevation) {
	// Each octave repeats around the full azimuth, including the warped silhouette.
	vec2 p = vec2(atan(dir.x,dir.z)/TAU*56.0,elevation*26.0)+vec2(8.68,4.29);
	float eddy = sky_noise(p*2.0+vec2(1.6,3.1),112.0)-.5;
	vec2 warped = p+vec2(eddy*.44,eddy*.53);
	float body = sky_noise(warped,56.0);
	float scallops = sky_noise(warped*2.0+vec2(2.3,8.1),112.0);
	float filament = sky_noise(p*5.0+vec2(5.1,2.35),280.0);
	float wisps = sky_noise(warped*9.0+1.2,504.0);
	float density = .48*body+.30*scallops+.15*filament+.07*wisps;
	float edge = clamp(fwidth(density)*.67,.0015,.015);
	float deck = smoothstep(.578-edge,.608+edge,density);
	float layer = smoothstep(.012,.079,dir.y)*(1.0-.56*smoothstep(.48,.83,dir.y));
	float shoulder = sky_noise(warped-vec2(.14,.25),56.0)-body;
	float lit_top = smoothstep(-.025,.22,shoulder);
	float depth = smoothstep(.59,.78,density);
	return vec3(deck*layer,lit_top,depth);
}

vec3 lunar_disc(vec3 dir,float alignment) {
	const float radius = .0326;
	vec3 side = normalize(cross(vec3(0.0,1.0,0.0),moon_direction));
	vec3 up = cross(moon_direction,side);
	vec2 disc = vec2(dot(dir,side),dot(dir,up))/radius;
	float distance_to_center = length(disc);
	float surface = 1.0-smoothstep(.971,1.02,distance_to_center);
	float basin = sky_noise(disc*2.32+vec2(8.1,6.2),64.0)*.69+sky_noise(disc*7.2+4.8,64.0)*.31;
	float seas = smoothstep(.39,.71,basin);
	float limb = 1.0-smoothstep(.74,1.04,distance_to_center);
	float ray_crater = exp(-dot(disc-vec2(.24,-.42),disc-vec2(.24,-.42))*28.0)*.17;
	vec3 pigment = mix(vec3(.47,.63,.86),vec3(.85,.92,1.0),clamp((1.0-seas)*.90+limb*.10+ray_crater,0.0,1.0));
	float halo = pow(alignment,116.0)*.063+pow(alignment,440.0)*.13+pow(alignment,1310.0)*.12;
	return pigment*surface+vec3(.19,.48,.94)*halo*(1.0-.64*surface);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	vec3 plate = painted_landscape(d);
	float low_cloud = 1.0-smoothstep(.015,.56,d.y);
	float amber_light = daylight*(1.0-smoothstep(.15,.58,sun_direction.y));
	float facing_sun = .5+.5*dot(d,sun_direction);
	float soft_glow = low_cloud*amber_light*(.16+.20*pow(facing_sun,3.0));
	vec3 warm_mist = mix(vec3(.69,.61,.75),vec3(.94,.81,.65),pow(facing_sun,3.0));
	plate = mix(plate,warm_mist,soft_glow);
	if (daylight>=0.9999 && twilight<0.0001) {
		COLOR = plate;
	} else {
		float elevation = asin(clamp(d.y,-1.0,1.0));
		float horizon = 1.0-smoothstep(-0.015,0.65,elevation);
		float ink = dot(plate,vec3(0.25,0.58,0.17));
		vec3 night = mix(vec3(.025,.087,.235),vec3(.077,.277,.582),horizon)
			+ vec3(.019,.047,.082)*ink;
		vec3 color = mix(night,plate,daylight);
		float setting = max(0.0,dot(d,sun_direction));
		vec3 amber = mix(vec3(0.31,0.26,0.40),vec3(0.93,0.53,0.33),pow(setting,3.0));
		color = mix(color,amber*(0.62+0.38*ink),twilight*horizon*0.78);
		color += vec3(0.95,0.59,0.27)*twilight*smoothstep(0.99965,0.99987,setting)*smoothstep(0.005,0.06,d.y);
		float dark = (1.0-daylight)*(1.0-.80*twilight);
		float align = max(0.0,dot(d,moon_direction));
		vec3 clouds = cloud_layer(d,elevation);
		float moonlight = pow(align,8.0)*smoothstep(.025,.16,moon_direction.y);
		vec3 cloud_color = mix(vec3(.098,.267,.503),vec3(.295,.507,.799),
			clouds.z*.47+clouds.y*.22+moonlight*.23);
		color = mix(color,cloud_color,dark*clouds.x*.91);
		float clear_sky = 1.0-smoothstep(.03,.53,clouds.x);
		color += vec3(.53,.69,.95)*stars(d,elevation)*dark*clear_sky;
		if (align > .94) {
			float cloud_cover = clouds.x*smoothstep(.965,.997,align);
			color += dark*smoothstep(.006,.055,moon_direction.y)*(1.0-cloud_cover*.53)*lunar_disc(d,align);
		}
		COLOR = color;
	}
}
