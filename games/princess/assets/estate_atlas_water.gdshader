shader_type spatial;
render_mode unshaded, world_vertex_coords;

uniform float daylight = 1.0;
uniform vec3 sun_direction = vec3(0.34, 0.86, 0.38);
uniform vec3 moon_direction = vec3(0.89, 0.27, 0.37);
uniform vec4 legacy_water;
uniform vec4 surveyed_river;
uniform vec4 canal_bounds;
uniform vec4 moon_canal;
uniform vec4 moon_bridge_span;
uniform vec4 moon_headwaters;
uniform vec3 moon_lamps[6];
uniform vec3 east_quay_lamps[3];
uniform int east_quay_lamp_count = 0;
varying vec3 surface_position;

#include "res://games/princess/assets/estate_atlas_water_shading.gdshaderinc"

void vertex() {
	surface_position = VERTEX;
}

float lamp_streak(vec3 p,vec3 eye,vec3 lamp,float current) {
	float eye_height = max(eye.y-p.y,.12);
	float lamp_height = max(lamp.y-p.y,.12);
	vec2 highlight = mix(lamp.xz,eye.xz,lamp_height/(lamp_height+eye_height));
	vec2 along = normalize(eye.xz-lamp.xz+vec2(.001,.004));
	vec2 tangent = vec2(-along.y,along.x);
	vec2 offset = p.xz-highlight;
	float range = dot(offset,along);
	float across = dot(offset,tangent);
	float distance = abs(range);
	float disturbance = atlas_ripple_noise(vec2(range*2.43-TIME*.85,across*3.3+current));
	float swell = sin(range*4.54-TIME*1.62+disturbance*2.2)*(.067+min(distance,6.0)*.049);
	float width = .31+min(distance,6.0)*.093;
	float ribbon = (1.0-smoothstep(width*.15,width,abs(across+swell)))*exp(-distance*.23);
	float phase = range*8.1+across*1.38-TIME*2.02+disturbance*3.6;
	float wave = .5+.5*cos(phase);
	float detail = 1.0-smoothstep(.29,1.40,fwidth(phase));
	float flecks = atlas_ripple_noise(vec2(range*4.2+TIME*.99,across*7.3-current*.42));
	float fragments = smoothstep(.26,.79,disturbance*.38+flecks*.29+wave*.33*detail);
	return ribbon*(fragments*.87+smoothstep(.24,.79,wave)*.13*detail);
}

vec3 canal_water(vec3 p,vec3 eye,float night) {
	vec2 bank_space = p.xz-moon_canal.xy;
	float current = atlas_ripple_noise(bank_space*.29+vec2(.14,.24)*TIME);
	float cross_flow = atlas_ripple_noise(bank_space*vec2(.77,.44)-vec2(.04,.22)*TIME);
	float first = dot(bank_space,vec2(.65,.17))+cross_flow*2.1+TIME*.98;
	float second = dot(bank_space,vec2(-.34,1.20))+current*3.4-TIME*1.35;
	float chop = dot(bank_space,vec2(1.83,2.61))+cross_flow*3.4-TIME*2.1;
	float chop_strength = 1.0-smoothstep(.21,.88,fwidth(chop));
	vec3 normal = normalize(vec3(cos(first)*.039+sin(second)*.018+cos(chop)*.019*chop_strength,
		1.0,sin(first)*.024+cos(second)*.035+sin(chop)*.017*chop_strength));
	vec3 view = normalize(eye-p);
	vec3 reflected = reflect(-view,normal);
	float fresnel = pow(1.0-clamp(dot(view,normal),0.0,1.0),3.7);
	float depth = atlas_water_depth(p);
	float shallows = 1.0-smoothstep(.09,2.01,depth);
	vec3 base = mix(vec3(.043,.24,.31),vec3(.19,.49,.49),shallows);
	vec3 moonlit_river = mix(vec3(.039,.235,.41),vec3(.056,.42,.58),shallows);
	vec3 sky = mix(vec3(.44,.67,.82),vec3(.067,.374,.60),night);
	vec3 color = mix(mix(base,moonlit_river,night),sky,.71*fresnel);
	float crests = sin(second*1.58+sin(first)*.34)*.31 + .43*current + .26*cross_flow;
	float edge = (1.0-smoothstep(.13,.48,depth+sin(second)*.047))*smoothstep(.30,.81,crests);
	float waterlines = smoothstep(.44,.80,crests)*(1.0-smoothstep(.20,1.10,depth));
	color += vec3(.39,.64,.70)*(edge*.24+waterlines*.044)*mix(1.0,.66,night);
	float slivers = smoothstep(.52,.88,crests+.12*sin(chop))*chop_strength;
	color += vec3(.15,.28,.43)*slivers*(.12+.13*fresnel)*(.50+.50*night);
	float moon_facing = max(0.0,dot(reflected,normalize(moon_direction)));
	float moon_glint = .79*pow(moon_facing,104.0)+.21*pow(moon_facing,33.0);
	float sun_glint = pow(max(0.0,dot(reflected,normalize(sun_direction))),89.0);
	float flicker = .27+.73*smoothstep(.34,.84,current*.48+cross_flow*.52);
	color += vec3(.31,.61,.95)*moon_glint*flicker*.48*night*smoothstep(0.0,.15,moon_direction.y);
	color += vec3(.66,.72,.67)*sun_glint*flicker*.51*(1.0-night);
	vec2 span = moon_bridge_span.zw-moon_bridge_span.xy;
	float t = clamp(dot(p.xz-moon_bridge_span.xy,span)/max(dot(span,span),.01),0.0,1.0);
	float near_arch = 1.0-smoothstep(1.65,4.20,length(p.xz-moon_bridge_span.xy-span*t));
	color *= mix(1.0,.57,near_arch);
	if (night>.006) {
		float reflection = 0.0;
		for (int i=0;i<6;i++) {
			reflection += lamp_streak(p,eye,moon_lamps[i],current);
		}
		for (int i=0;i<east_quay_lamp_count;i++) {
			reflection += lamp_streak(p,eye,east_quay_lamps[i],current)*1.31;
		}
		float amber = min(reflection,1.04)*night*.90*mix(1.0,.34,near_arch);
		color = color*(1.0-.29*amber)+vec3(1.26,.54,.111)*amber;
	}
	return color;
}

float headwater_coverage(vec2 point,float height) {
	vec2 texel = (point-atlas_origin)/atlas_spacing;
	vec2 part = fract(texel);
	ivec2 index = ivec2(floor(texel));
	ivec2 upper = textureSize(atlas_hydrology,0)-ivec2(1);
	float coverage = 0.0;
	for (int i=0;i<4;i++) {
		ivec2 shift = ivec2(i%2,i/2);
		vec3 hydrology = texelFetch(atlas_hydrology,clamp(index+shift,ivec2(0),upper),0).rgb;
		float level = dot(hydrology.rg,vec2(256.0,1.0))*(255.0*.025)-128.0;
		vec2 factor = mix(vec2(1.0)-part,part,vec2(shift));
		coverage += factor.x*factor.y*step(.001,hydrology.b)*(1.0-smoothstep(.43,1.05,abs(height-level)));
	}
	return coverage;
}

void fragment() {
	vec2 p = surface_position.xz;
	if (all(greaterThanEqual(p, legacy_water.xy)) && all(lessThan(p, legacy_water.zw))) {
		discard;
	}
	if (all(greaterThanEqual(p, surveyed_river.xy)) && all(lessThan(p, surveyed_river.zw))) {
		discard;
	}
	bool headwaters = all(greaterThan(p,moon_headwaters.xy)) && all(lessThan(p,moon_headwaters.zw));
	if (headwaters) {
		float bank = atlas_ripple_noise(p*.77)*.068;
		if (headwater_coverage(p,surface_position.y)<.49+bank) discard;
	} else if (surface_position.y > 70.0 || UV.y > 0.5) {
		vec2 cell = floor((p - atlas_origin) / atlas_spacing + 0.5);
		ivec2 size_in_texels = textureSize(atlas_hydrology, 0);
		ivec2 address = ivec2(clamp(cell, vec2(0.0), vec2(size_in_texels) - 1.0));
		vec3 water = texelFetch(atlas_hydrology, address, 0).rgb;
		float level = dot(water.rg, vec2(256.0, 1.0)) * (255.0 * 0.025) - 128.0;
		if (water.b < 0.001 || abs(level - surface_position.y) > 4.6 ||
			(UV.y > 0.5 && abs(water.b * 255.0 - UV.x) > 0.49)) discard;
	}
	vec2 moon_edge = min(p-moon_canal.xy,moon_canal.zw-p);
	float canal = smoothstep(0.0,17.0,min(moon_edge.x,moon_edge.y));
	float evening = 1.0-smoothstep(.16,.82,daylight);
	vec3 color = vec3(0.0);
	if (canal<1.0) {
		color = atlas_water_color(surface_position,CAMERA_POSITION_WORLD,UV.x,daylight,sun_direction,moon_direction,TIME);
	}
	if (all(greaterThan(p,canal_bounds.xy)) && all(lessThan(p,canal_bounds.zw))) {
		vec2 bank = min(p-canal_bounds.xy,canal_bounds.zw-p);
		float ripple = atlas_ripple_noise(vec2(p.x*.88+TIME*.13,p.y*.38-TIME*.30));
		float streak = atlas_ripple_noise(vec2(p.x*2.28+ripple*.56,p.y*.087+TIME*.038));
		float highlight = smoothstep(.57,.91,ripple*.47+streak*.53);
		float margin = 1.0-smoothstep(.74,3.8,bank.x);
		float crests = sin(p.y*2.8+sin(p.x*1.43+TIME*.58)*.41-TIME*.76);
		float glimmer = smoothstep(.63,.95,crests*.29+.61*ripple+.23*streak);
		vec3 clear = color*vec3(.63,.96,1.12)+vec3(.005,.025,.044)*daylight;
		clear += vec3(.15,.25,.29)*(glimmer*.46+highlight*.18)*daylight;
		color = mix(clear,vec3(.41,.45,.35),highlight*margin*.45*daylight);
	}
	if (canal>.001) {
		color = mix(color,canal_water(surface_position,CAMERA_POSITION_WORLD,evening),canal);
	}
	ALBEDO = color;
}
