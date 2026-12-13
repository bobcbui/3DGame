uniform vec3 sun_direction = vec3(-0.40,0.71,0.58);
uniform vec3 moon_direction = vec3(0.89,0.27,0.37);
uniform float daylight = 1.0;
uniform sampler2D lake_depth : filter_linear, repeat_disable;
uniform vec2 lake_origin = vec2(-352.0, 48.0);
uniform vec2 lake_extent = vec2(704.0, 400.0);
uniform sampler2D yunlan_bed : filter_linear, repeat_disable;
uniform vec4 yunlan_grid; // center XZ, half size, waterline in island coordinates
uniform float yunlan_max_depth;
varying vec3 surface;
varying vec2 river_extents;

#include "res://games/princess/assets/estate_atlas_water_shading.gdshaderinc"

#ifdef LAKE_COVE_SURFACE
uniform vec4 cove_bounds;
#include "res://engine/rendering/landscape/painted_horizon.gdshaderinc"
#endif

float hash_cell(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.345);
	return fract(p.x * p.y);
}

float water_noise(vec2 p) {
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
	surface = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	river_extents = UV;
}

void fragment() {
	vec2 p = surface.xz;
	float broad = sin(dot(p, vec2(0.19, 0.14)) + TIME * 0.36);
	float cross_wave = sin(dot(p, vec2(-0.11, 0.23)) - TIME * 0.27);
	float ripple = sin(dot(p, vec2(0.74, -0.57)) + broad * 1.2 + cross_wave * 0.6 + TIME * 0.93);
	float long_ripple = sin(dot(p, vec2(0.31, 0.075)) + TIME * 0.31);
	float cross_ripple = sin(dot(p, vec2(-0.09, 0.37)) - TIME * 0.24);
	float detail = water_noise(p * 0.19 + vec2(TIME * 0.018, -TIME * 0.012));
	vec3 normal = normalize(vec3(
		0.044 * (broad + ripple * 0.38 + long_ripple * 0.19),
		1.0,
		0.038 * (cross_wave + ripple * 0.34 + cross_ripple * 0.20)
	));
	vec3 view_direction = normalize(CAMERA_POSITION_WORLD - surface);
	float facing = max(dot(normal, view_direction), 0.0);
	float fresnel = pow(1.0 - facing, 3.2);
	vec2 lake_uv = (p-lake_origin)/lake_extent;
	bool in_survey = all(greaterThanEqual(lake_uv,vec2(0.0))) && all(lessThanEqual(lake_uv,vec2(1.0)));
	vec2 texels = vec2(textureSize(lake_depth, 0));
	float depth = in_survey ? texture(lake_depth,(lake_uv*(texels-1.0)+0.5)/texels).r : 6.0;
	vec2 shore_at = p - yunlan_grid.xy;
	float island = 1.0 - smoothstep(2.1,4.5,length(shore_at)/max(yunlan_grid.z,.01));
	float shore_margin = yunlan_grid.z - max(abs(shore_at.x),abs(shore_at.y));
	if (shore_margin > 0.) {
		float grid_size = float(textureSize(yunlan_bed,0).x);
		vec2 uv = .5 + shore_at * ((grid_size-1.)/(2.*yunlan_grid.z*grid_size));
		float island_depth = yunlan_grid.w - textureLod(yunlan_bed,uv,0.).r;
		// The flat submerged part of the island mesh should not outline the
		// rectangular survey when it meets the deeper original lake bed.
		float weight = (1. - smoothstep(.72*yunlan_max_depth,yunlan_max_depth,island_depth))
			* smoothstep(0.,.95,shore_margin);
		depth = mix(depth,island_depth,weight);
	}
	float ocean_shallows = 1.0 - smoothstep(0.32, 5.25, depth);
	float river_mask = smoothstep(-2410.0, -2360.0, p.y) * (1.0 - smoothstep(-1320.0, -1270.0, p.y));
	float river_x = -185.0 + 173.0 * sin((p.y + 1350.0) * 0.0045) + 91.0 * sin((p.y + 1100.0) * 0.009);
	float river_offset = p.x - river_x;
	float river_extent = river_offset < 0.0 ? river_extents.x : river_extents.y;
	float bank_distance = abs(abs(river_offset) - river_extent);
	float shore_depth = max(0.0, min(river_offset + river_extents.x, river_extents.y - river_offset));
	float river_shallows = 1.0 - smoothstep(2.5, 10.0, shore_depth);
	float shallows = mix(ocean_shallows, river_shallows, river_mask);
	float bank_noise = water_noise(p * 0.24 + vec2(TIME * 0.018, -TIME * 0.013));
	float river_foam = (1.0 - smoothstep(0.25, 2.8, bank_distance))
		* mix(0.18, 0.78, smoothstep(0.32, 0.70, bank_noise)) * river_mask;
	float foam_depth = abs(depth - (0.26 + ripple * 0.17 + bank_noise * 0.11));
	float shore_foam = (1.0-smoothstep(0.085,0.40,foam_depth)) * smoothstep(0.24,0.67,bank_noise) * (1.0-river_mask);
	float streak_phase = sin(dot(p,vec2(1.24,-0.43))+1.72*detail+TIME*.91);
	float streak = smoothstep(.73,.96,streak_phase)*smoothstep(.45,.70,bank_noise)
		*(1.0-smoothstep(275.0,720.0,length(CAMERA_POSITION_WORLD-surface)));
	float shoal_light = 0.;
	if (island > 0.) {
		// Short broken facets instead of continuous parallel specular stripes.
		vec2 wave = vec2(.86*p.x+.50*p.y,.86*p.y-.50*p.x);
		float crest = atlas_ripple_noise(wave*vec2(.92,2.31)+vec2(.13,-.23)*TIME+.37*ripple);
		float swirl = atlas_ripple_noise(wave*vec2(1.92,4.1)+vec2(-.24,.42)*TIME+crest*.54);
		float chop = .63*crest + .37*swirl;
		float flecks = smoothstep(.72,.9,chop);
		float surge = .12 + .06*ripple + .11*(crest-.5);
		float edge = 1. - smoothstep(.012,.082,abs(depth-surge));
		float froth = edge*smoothstep(.32,.70,chop)*.77 + .21*(1.-smoothstep(.0,.065,depth));
		shoal_light = (.11 * (crest - .5) + .06*(swirl-.5) + .09 * flecks) * shallows;
		shore_foam = mix(shore_foam,froth,island);
		streak = mix(streak, flecks + .17*smoothstep(.47,.74,chop),island);
	}
	float sun_align = max(0.0, dot(reflect(-sun_direction, normal), view_direction));
	float sun_glint = (pow(sun_align, 72.0) * .72 + pow(sun_align, 21.0)*.28) * daylight;
	float moon_glint = pow(max(0.0, dot(reflect(-moon_direction, normal), view_direction)), 112.0)
		* (1.0 - daylight) * smoothstep(.0,.15,moon_direction.y);
	vec2 caustic_flow = vec2(TIME * 0.045, -TIME * 0.031) + vec2(broad, cross_wave) * 0.18;
	float caustic = smoothstep(0.73, 0.95, water_noise(p * 0.62 + caustic_flow)) * shallows;
	float glimmer = smoothstep(0.91, 0.985, water_noise(p * 1.08 + vec2(TIME * 0.026, TIME * 0.019))) * daylight;
	vec3 deep_day = vec3(0.039, 0.265, 0.405);
	vec3 shallow_day = vec3(0.12, 0.52, 0.46);
	vec3 deep_night = vec3(0.012, 0.055, 0.12);
	vec3 shallow_night = vec3(0.035, 0.17, 0.22);
	vec3 daytime = mix(deep_day, shallow_day, shallows * 0.88);
	vec3 nighttime = mix(deep_night, shallow_night, shallows * 0.80);
	vec3 water_color = mix(nighttime, daytime, daylight);
	if (island > 0.) {
		float shelf = 1.-smoothstep(.12,.96*yunlan_max_depth,depth);
		vec3 lagoon = mix(vec3(.072,.345,.495),vec3(.14,.57,.59),shelf);
		lagoon = mix(lagoon,vec3(.49,.685,.61),1.-smoothstep(.0,.37,depth));
		lagoon *= .95 + .095*detail + .046*bank_noise;
		lagoon += shoal_light;
		water_color = mix(water_color,lagoon,island*daylight);
	}
	water_color *= 0.95 + broad * 0.024 + cross_wave * 0.020 + long_ripple * 0.010 + (detail - 0.5) * 0.050;
	vec3 foam = mix(vec3(0.38,0.49,0.58),vec3(0.83,0.91,0.86),daylight);
	water_color = mix(water_color, foam, max(river_foam * 0.46, shore_foam * .69));
	vec3 sky_cast = mix(vec3(0.18,0.27,0.44),vec3(0.52,0.68,0.80),daylight);
	water_color = mix(water_color, sky_cast, fresnel * 0.49);
	water_color = mix(water_color, vec3(0.66, 0.83, 0.78), glimmer * (0.035 + fresnel * 0.045));
	water_color = mix(water_color,vec3(.68,.82,.90), streak * daylight * (.12+.29*fresnel));
	water_color += vec3(0.055, 0.15, 0.13) * caustic * (0.32 + 0.58 * daylight);
#ifdef LAKE_COVE_SURFACE
	vec2 inner = min(p-cove_bounds.xy,cove_bounds.zw-p);
	float cove_edge = min(inner.x,inner.y);
	float cove = smoothstep(0.10, 5.0, cove_edge);
	vec3 reflected_sky = painted_landscape(reflect(-view_direction,normal));
	water_color = mix(water_color, reflected_sky, cove * daylight * (0.045 + 0.25*fresnel));
	float clear_water = (1.0-smoothstep(0.24,4.5,depth)) * (1.0-fresnel*.82);
	ALPHA = 1.0-cove*clear_water*(0.55+daylight*.22)*(1.0-shore_foam*.56);
#endif
	float outer_lake = p.y > 58.9 ? 1.0 - smoothstep(-654.9,-491.0,p.x) : 0.0;
	ALBEDO = water_color * (1.0 - outer_lake);
	vec3 glints = vec3(0.96, 0.83, 0.65) * sun_glint * (.08 + .13 * glimmer)
		+ vec3(0.35, 0.49, 0.72) * moon_glint * 0.016 + vec3(0.27, 0.44, 0.52) * glimmer * (.009+.033*fresnel);
	EMISSION = glints * (1.0 - outer_lake);
	if (outer_lake > 0.001) {
		EMISSION += atlas_water_color(surface, CAMERA_POSITION_WORLD, 2.0, daylight, sun_direction, moon_direction, TIME) * outer_lake;
	}
	ROUGHNESS = mix(mix(0.48, 0.67, shallows), 0.88, river_foam * 0.55);
	SPECULAR = 0.12 * (1.0 - outer_lake);
	NORMAL = normalize((VIEW_MATRIX*vec4(normal,0.0)).xyz);
}
