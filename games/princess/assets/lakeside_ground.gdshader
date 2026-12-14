shader_type spatial;
render_mode world_vertex_coords;

#include "res://games/princess/assets/lakeside_flagstones.gdshaderinc"
#include "res://games/princess/assets/meadow_palette.gdshaderinc"

varying vec2 location;
varying float altitude;
varying vec3 terrain_normal;
varying float road_cover;
varying float port_paving;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D cliff_grain : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 river_cliffs;
uniform vec2 tidal_shelf = vec2(-1e5);
uniform vec4 coast_bounds;
uniform vec4 winter_bounds;
uniform vec2 winter_highland_edge = vec2(0.,1.);
uniform vec4 winter_valley;
uniform vec4 highland_bounds;
uniform vec2 winter_snowline = vec2(112.0,181.0);
uniform vec4 frontier_dunes;
uniform vec4 frontier_basalt;
uniform vec4 frontier_meadow;
uniform vec4 frontier_foothills;
uniform vec4 frontier_gorge;
uniform vec4 woodland_bounds;
uniform vec4 market_cliffs;
uniform vec4 garden_circle;
uniform int lamp_count = 0;
uniform vec4 lamp_pools[6];
uniform vec4 workshop_paving;
uniform vec4 garden_escarpment;
uniform vec4 mill_escarpment;
uniform vec4 reading_bluffs;
uniform vec4 harbor_headland;
uniform vec4 moon_bluffs;
uniform vec4 moon_quay_bounds;
uniform float moon_quay_water;
uniform vec2 moon_west_edge[9];
uniform vec2 moon_east_edge[12];

float hash_cell(vec2 p) {
	// Multiplying 30 km coordinates by 311.7 before fract erased the
	// variation in the eastern and western districts on 32-bit GPUs.
	return grain_hash(p).x;
}

float quay_distance(vec2 p,vec2 a,vec2 b) {
	vec2 axis = b-a;
	float along = clamp(dot(p-a,axis)/max(dot(axis,axis),.001),0.0,1.0);
	return length(p-a-axis*along);
}

float moon_bank_reach(vec2 p) {
	vec2 margin = min(p-moon_quay_bounds.xy,moon_quay_bounds.zw-p);
	if (min(margin.x,margin.y)<=0.0) return 0.0;
	float distance = 100.0;
	for (int i=1;i<9;i++) distance = min(distance,quay_distance(p,moon_west_edge[i-1],moon_west_edge[i]));
	for (int i=1;i<12;i++) distance = min(distance,quay_distance(p,moon_east_edge[i-1],moon_east_edge[i]));
	return (1.0-smoothstep(1.4,7.9,distance))*smoothstep(0.0,2.25,min(margin.x,margin.y));
}

float field_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash_cell(cell);
	float b = hash_cell(cell + vec2(1.0, 0.0));
	float c = hash_cell(cell + vec2(0.0, 1.0));
	float d = hash_cell(cell + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

vec3 harbor_paving(vec2 position, float fine) {
	vec2 sample_at = position / vec2(0.81,0.64);
	vec2 base = floor(sample_at);
	float distance1 = 10.0;
	float distance2 = 10.0;
	float variation = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 cell = base + vec2(float(x),float(y));
			vec2 jitter = vec2(hash_cell(cell),hash_cell(cell+vec2(15.7,13.6)));
			vec2 offset = cell + 0.5 + (jitter-0.5)*0.64 - sample_at;
			float distance2_cell = dot(offset,offset);
			if (distance2_cell < distance1) {
				distance2 = distance1;
				distance1 = distance2_cell;
				variation = hash_cell(cell+vec2(2.5,35.0));
			} else {
				distance2 = min(distance2,distance2_cell);
			}
		}
	}
	float edge = distance2-distance1;
	float joint = smoothstep(0.018,0.107,edge);
	float detail = max(fwidth(sample_at.x), fwidth(sample_at.y));
	joint = mix(joint,0.79,smoothstep(0.1,0.45,detail));
	float moss = smoothstep(.57,.83,field_noise(position*.19))*smoothstep(.015,.083,edge)
		*(1.0-smoothstep(.084,.17,edge))*(1.0-smoothstep(.1,.43,detail));
	vec3 rock = mix(vec3(.36,.42,.47),vec3(.62,.60,.54),variation*.76+fine*.24);
	vec3 slab = mix(vec3(.26,.28,.28),rock,joint)*mix(.86,1.11,fine);
	return mix(slab,vec3(.27,.35,.21),moss*.65);
}

vec3 garden_paving(vec2 at, vec3 slabs) {
	vec2 offset = at-garden_circle.xy;
	float radius = length(offset);
	if (garden_circle.w<.5 || radius>garden_circle.z+3.6) {
		return slabs;
	}
	float outer = 1.0-smoothstep(garden_circle.z+1.5,garden_circle.z+3.5,radius);
	vec3 pale = slabs*vec3(1.23,1.23,1.12)+vec3(.062,.054,.027);
	return mix(slabs,pale,outer);
}

void vertex() {
	location = VERTEX.xz;
	altitude = VERTEX.y;
	terrain_normal = normalize(NORMAL);
	road_cover = UV2.x;
	port_paving = UV2.y;
}

void fragment() {
	float broad = field_noise(location * 0.026);
	float patch = field_noise(location * 0.091 + vec2(17.0, 31.0));
	float clover_patch = field_noise(location * 0.22 + vec2(43.0, 13.0));
	vec2 turf_warp = vec2(sin(location.y * 0.017 + location.x * 0.009),
		sin(location.x * 0.014 - location.y * 0.011)) * 0.055;
	vec3 painted_turf = texture(grain, location * 0.061 + turf_warp).rgb;
	float fine = texture(grain, location * 0.23).g;
	float meadow = smoothstep(0.27, 0.75, broad * 0.58 + patch * 0.42);
	vec3 base = COLOR.rgb * 0.81;
	float atlas = COLOR.a;
	vec2 woodland_edge = min(location - woodland_bounds.xy, woodland_bounds.zw - location);
	float woodland = smoothstep(0.0, 112.0, min(woodland_edge.x, woodland_edge.y)) * atlas;
	vec3 color = base * mix(vec3(.95,.98,.92),vec3(1.,1.02,.96),meadow);
	float turf_cover = smoothstep(-9.0, 5.0, altitude) * (1.0 - smoothstep(205.0, 270.0, altitude));
	vec3 illustrated_grass = painted_turf * vec3(1.01, 0.98, 1.04);
	float grass_luma = dot(illustrated_grass, vec3(0.29, 0.57, 0.14));
	illustrated_grass = mix(vec3(grass_luma), illustrated_grass, 0.84);
	// Let the hand-painted grass texture break up the height-map tint at game distance.
	color = mix(color, illustrated_grass, turf_cover * mix(0.48,0.34,atlas));
	// Do not recolor the authored dry plateaus, riverbeds, scree or snow.
	float grass_mask = smoothstep(.015,.10,COLOR.g - max(COLOR.r,COLOR.b))
		* smoothstep(.71,.94,terrain_normal.y) * turf_cover;
	float view_distance = distance(CAMERA_POSITION_WORLD, vec3(location.x, altitude, location.y));
	float sun = .82 * pasture_light(location) + .18 * clover_patch;
	sun = mix(sun,.36 + .26 * meadow, smoothstep(30.,136.,view_distance));
	vec3 pasture = pigment(meadow_color(sun + .20 * (fine - .5))) * (.95 + .16 * (grass_luma - .45));
	color = mix(color,pasture,grass_mask * .87);
	vec3 forest_turf = color * mix(vec3(0.70, 0.89, 0.77), vec3(0.86, 1.03, 0.81), meadow);
	color = mix(color, forest_turf, woodland * 0.66);
	color *= 0.96 + (fine - 0.5) * 0.12;
	color *= 0.97 + (patch - 0.5) * 0.13;
	color = mix(color, color * vec3(0.94, 1.00, 0.93), smoothstep(0.50, 0.82, clover_patch) * 0.18);
	float dry_speckle = smoothstep(0.70, 0.91, field_noise(location * 0.19 + vec2(53.0, 7.0)));
	vec3 dry_blades = color * vec3(1.06, 1.02, 0.94);
	color = mix(color, dry_blades, dry_speckle * 0.12);
	float steepness = 1.0 - smoothstep(0.58, 0.88, terrain_normal.y);
	float highland_rock = smoothstep(142.0, 224.0, altitude) * 0.23;
	vec2 highland_margin = min(location-highland_bounds.xy,highland_bounds.zw-location);
	float highlands = smoothstep(0.0,62.0,min(highland_margin.x,highland_margin.y))*atlas;
	float exposed_rock = clamp(steepness * 0.72 + highland_rock, 0.0, 0.76);
	vec3 stone = mix(color * vec3(0.68, 0.63, 0.55), vec3(0.52, 0.57, 0.59), smoothstep(62.0, 118.0, altitude));
	float band_phase = location.y * 0.11 + (broad - 0.5) * 2.4 + (patch - 0.5) * 1.8;
	float stone_bands = smoothstep(0.72, 0.89, 0.5 + 0.5 * sin(band_phase));
	stone *= 0.92 + (broad - 0.5) * 0.12 + (fine - 0.5) * 0.10 + stone_bands * 0.08;
	stone *= mix(vec3(0.92, 0.98, 1.05), vec3(1.05, 0.99, 0.91), stone_bands * 0.42);
	vec2 local_river = (location - river_cliffs.xy) / max(river_cliffs.zw, vec2(1.0));
	float gorge_rock = (1.0 - smoothstep(0.47, 1.0, dot(local_river, local_river))) * steepness;
	vec2 shore_extent = min(location - coast_bounds.xy, coast_bounds.zw - location);
	float coastal = smoothstep(0.0, 139.0, min(shore_extent.x, shore_extent.y)) * atlas;
	float sea_cliff = coastal * (1.0 - smoothstep(0.39, 0.93, terrain_normal.y + 0.035 * (patch - 0.5)));
	vec2 market_ridge = (location-market_cliffs.xy)/max(market_cliffs.zw,vec2(1.0));
	float market_rock = (1.0-smoothstep(.36,1.14,length(market_ridge))) * steepness;
	vec2 garden_local = (location-garden_escarpment.xy)/max(garden_escarpment.zw,vec2(1.0));
	vec2 mill_local = (location-mill_escarpment.xy)/max(mill_escarpment.zw,vec2(1.0));
	vec2 reading_local = (location-reading_bluffs.xy)/max(reading_bluffs.zw,vec2(1.0));
	vec2 harbor_rock = (location-harbor_headland.xy)/max(harbor_headland.zw,vec2(1.0));
	vec2 moon_rock = (location-moon_bluffs.xy)/max(moon_bluffs.zw,vec2(1.0));
	float town_bluffs = max(1.0-smoothstep(.56,1.21,length(garden_local)),
		1.0-smoothstep(.49,1.19,length(mill_local)));
	town_bluffs = max(town_bluffs,1.0-smoothstep(.45,1.25,length(reading_local)));
	town_bluffs = max(town_bluffs,1.0-smoothstep(.50,1.19,length(harbor_rock)));
	town_bluffs = max(town_bluffs,1.0-smoothstep(.46,1.27,length(moon_rock)));
	float bluff_rock = town_bluffs*(1.0-smoothstep(.64,.96,terrain_normal.y));
	float cliff_rock = max(bluff_rock,max(market_rock,gorge_rock * .98));
	float crag = max(sea_cliff, atlas * max(cliff_rock, smoothstep(39.0, 105.0, altitude) * steepness));
	if (crag > 0.02) {
		vec3 face = abs(normalize(terrain_normal));
		vec3 weight = face * face / max(0.001, dot(face, face));
		vec3 grain_rock = texture(cliff_grain, vec2(location.y * 0.23, altitude * 0.38)).rgb * weight.x
			+ texture(cliff_grain, location * 0.29).rgb * weight.y
			+ texture(cliff_grain, vec2(location.x * 0.23, altitude * 0.38)).rgb * weight.z;
		float seam = sin(altitude * 0.34 + location.x * 0.074 - location.y * 0.043 + broad * 4.2 + patch * 2.24);
		float fracture = smoothstep(-0.35, 0.90, seam) * smoothstep(0.04, 0.83, broad * 0.4 + patch * 0.6);
		vec3 slate = mix(vec3(0.37,0.43,0.48),vec3(0.61,0.64,0.65),0.21+0.63*broad);
		vec3 coastal_chalk = mix(vec3(0.44,0.47,0.46),vec3(0.68,0.62,0.50),0.28+0.37*fracture+0.19*broad);
		slate = mix(slate, coastal_chalk, coastal);
		vec3 harbor_slate = mix(vec3(.26,.33,.40),vec3(.49,.54,.58),.31+.39*fracture+.21*broad);
		slate = mix(slate,harbor_slate,smoothstep(.08,.65,market_rock));
		slate = mix(slate,vec3(.61,.62,.55)*(.88+fracture*.17),bluff_rock*.88);
		slate *= (0.73 + grain_rock * 0.55) * mix(0.91,1.0,fracture);
		stone = mix(stone,slate,crag*0.96);
		exposed_rock = max(exposed_rock, crag*0.94);
	}
	color = mix(color, stone, exposed_rock);
	float escarpment = (1.0-smoothstep(.51,1.18,length(market_ridge))) * smoothstep(10.0,22.0,altitude);
	escarpment *= 1.0-smoothstep(.55,.89,terrain_normal.y);
	float strata = smoothstep(.49,.83,sin(altitude*.63+location.y*.071+broad*.9)*.5+.5);
	vec3 cliff_limestone = mix(vec3(.28,.35,.42),vec3(.47,.51,.56),.26+strata*.29+fine*.35);
	color = mix(color,cliff_limestone,clamp(escarpment*1.27,0.0,.94));
	float crescent = (1.0-smoothstep(.48,1.31,length(moon_rock)))*smoothstep(9.0,18.0,altitude);
	if (crescent>.003) {
		vec2 flank = location-moon_bluffs.xy;
		float vertical = dot(flank,vec2(.112,.324));
		float mineral = texture(cliff_grain,vec2(vertical*.89,altitude*.19)).r;
		float warp = field_noise(vec2(vertical*.49,altitude*.16));
		float column_run = vertical + .31*warp + .096*sin(altitude*.62+vertical*1.67);
		float joint = (1.0-smoothstep(.018,.073,abs(fract(column_run)-.5)))
			* smoothstep(.12,.67,mineral*.73+patch*.39);
		float strata_run = altitude*.204+dot(flank,vec2(.021,.049))+(warp-.5)*.36;
		float bedding = (1.0-smoothstep(.053,.19,abs(fract(strata_run)-.5)))*(.44+patch*.56);
		float facets = field_noise(vec2(floor(column_run)*1.39,floor(strata_run)*.88));
		float bright = clamp(.24+.45*facets+.29*mineral-.32*joint-.19*bedding,0.0,1.0);
		vec3 blue_slate = mix(vec3(.248,.340,.428),vec3(.54,.66,.79),bright);
		blue_slate *= mix(.86,1.15,smoothstep(.12,.81,fine));
		float face = 1.0-smoothstep(.57,.90,terrain_normal.y+patch*.043);
		vec3 ledge = mix(vec3(.239,.370,.237),vec3(.436,.489,.307),.17+.42*patch+.25*fine);
		color = mix(color,ledge,crescent*(1.0-face)*.65);
		color = mix(color,blue_slate,clamp(crescent*face*1.47,0.0,.95));
	}
	vec2 canyon = (location-vec2(-450.5,-601.0))/vec2(162.0,126.0);
	float iron_ore = (1.0-smoothstep(0.16,1.54,dot(canyon,canyon)))*atlas;
	float sediment = sin(altitude*0.197+location.x*0.024+location.y*0.037+(patch-0.5)*0.85);
	vec3 sandstone = mix(vec3(0.39,0.235,0.19),vec3(0.70,0.46,0.32),smoothstep(-0.63,0.78,sediment));
	sandstone *= mix(0.82,1.15,patch);
	color = mix(color,sandstone,iron_ore*(0.28+0.58*steepness));
	float lakeside = smoothstep(42.0,66.0,location.y) * (1.0-atlas);
	float chalk_face = lakeside * (1.0-smoothstep(0.59,0.94,terrain_normal.y));
	vec3 limestone = mix(vec3(0.39,0.42,0.44),vec3(0.66,0.63,0.57),.42+stone_bands*.34);
	color = mix(color,limestone,chalk_face*.78);
	float strandline = lakeside * smoothstep(-1.3,0.20,altitude)
		* (1.0-smoothstep(0.65+patch*.35,2.45,altitude));
	vec3 sand = mix(vec3(0.50,0.53,0.45),vec3(0.72,0.67,0.50),fine*.77);
	color = mix(color,sand,strandline*.78);
	float cove = (1.0-smoothstep(11.0,25.0,abs(location.x+24.0)))
		* smoothstep(64.0,75.0,location.y) * (1.0-smoothstep(91.0,105.0,location.y));
	float sand_shelf = cove * smoothstep(-3.4,-1.65,altitude) * (1.0-smoothstep(1.2,2.75,altitude));
	vec3 cove_sand = mix(vec3(.50,.48,.36),vec3(.77,.68,.48),fine*.74);
	color = mix(color,cove_sand,sand_shelf*.83);
	float shore_gravel = coastal * smoothstep(-1.70,0.25,altitude)
		* (1.0 - smoothstep(0.72+patch*0.34,4.5,altitude));
	color = mix(color, mix(vec3(0.48,0.50,0.43),vec3(0.72,0.62,0.45),0.35+0.56*fine),shore_gravel*.76);
	vec2 dune_reach = (location-frontier_dunes.xy)/max(frontier_dunes.zw,vec2(1.0));
	float dune = (1.0-smoothstep(0.28,1.20,length(dune_reach))) * atlas;
	vec2 basalt_reach = (location-frontier_basalt.xy)/max(frontier_basalt.zw,vec2(1.0));
	float basalt = (1.0-smoothstep(0.29,1.22,length(basalt_reach))) * atlas;
	vec2 meadow_reach = (location-frontier_meadow.xy)/max(frontier_meadow.zw,vec2(1.0));
	float violet_soil = (1.0-smoothstep(0.38,1.19,length(meadow_reach))) * atlas;
	vec2 foothill_reach = (location-frontier_foothills.xy)/max(frontier_foothills.zw,vec2(1.0));
	float foothill = (1.0-smoothstep(0.34,1.12,length(foothill_reach) + (broad-.5)*.17)) * atlas;
	vec3 foothill_grass = mix(vec3(.23,.36,.17),vec3(.48,.55,.23),.16+broad*.44+patch*.30);
	foothill_grass *= .77+fine*.43;
	color = mix(color,foothill_grass,foothill*(1.0-exposed_rock*.80)*.92);
	vec2 gorge_reach = (location-frontier_gorge.xy)/max(frontier_gorge.zw,vec2(1.0));
	float gorge_wall = (1.0-smoothstep(.44,1.17,length(gorge_reach))) * atlas * steepness;
	vec3 gorge_shale = mix(vec3(.27,.32,.34),vec3(.51,.53,.46),.22+fine*.36+stone_bands*.32);
	color = mix(color,gorge_shale,gorge_wall*.93);
	color = mix(color,mix(vec3(0.51,0.39,0.25),vec3(0.76,0.63,0.40),0.35+patch*.52),dune*.91);
	color = mix(color,mix(vec3(0.19,0.24,0.26),vec3(0.42,0.45,0.42),fine*.76+patch*.17),basalt*.85);
	color = mix(color,color*vec3(.95,.91,1.17),violet_soil*.53);
	float moving_caustic = sin(location.x*1.51+location.y*1.09+sin(location.y*1.44+TIME*.41)+TIME*.49)
		+ sin(location.x*1.17-location.y*1.31+cos(location.x*1.44-TIME*.34)-TIME*.39);
	float caustic_depth = cove * smoothstep(-2.8,-.28,altitude) * (1.0-smoothstep(.27,.39,altitude));
	color += vec3(.14,.14,.10)*smoothstep(1.63,1.96,moving_caustic)*caustic_depth;
	float snow_line = smoothstep(mix(280.0,233.0,atlas),mix(370.0,313.0,atlas),altitude)
		* smoothstep(0.28, 0.80, terrain_normal.y);
	vec2 winter_edge = min(location-winter_bounds.xy,winter_bounds.zw-location);
	float winter = smoothstep(0.0,101.0,min(winter_edge.x,winter_edge.y))*atlas;
	// Keep the northern snowfields where regional bounding rectangles overlap.
	float upland_border = smoothstep(winter_highland_edge.x, winter_highland_edge.y, location.y);
	winter *= 1.-highlands*upland_border*smoothstep(80.,220.,distance(location,winter_valley.xy));
	vec2 valley = (location-winter_valley.xy)/max(winter_valley.zw,vec2(1.0));
	float thaw = 1.0-smoothstep(0.26,1.25,length(valley));
	float west_frost = 1.0-smoothstep(470.0,1160.0,location.x-winter_bounds.x);
	float dusting = smoothstep(winter_snowline.x-54.0-west_frost*36.0,winter_snowline.y-west_frost*42.0,altitude);
	float snow_patch = (0.82 + (broad-0.5)*0.16 + (patch-0.5)*0.12)*dusting;
	snow_patch *= mix(0.42,1.0,smoothstep(0.12,0.70,terrain_normal.y));
	float packed_snow = clamp((1.0-thaw)*snow_patch,0.0,1.0)*winter;
	vec3 snow = mix(vec3(0.72, 0.78, 0.77), vec3(0.91, 0.88, 0.79), broad * 0.58 + patch * 0.42);
	color = mix(color, snow, snow_line * 0.62);
	vec3 snowdrifts = mix(vec3(0.46,0.56,0.66),vec3(0.83,0.87,0.90),0.31+fine*0.41+meadow*0.22);
	vec3 valley_grass = mix(vec3(0.30,0.43,0.22),vec3(0.57,0.66,0.31),0.27+patch*0.54);
	color = mix(color,valley_grass,thaw*winter*smoothstep(0.48,0.85,terrain_normal.y)*0.84);
	color = mix(color,snowdrifts,packed_snow*(1.0-road_cover*.46));
	vec3 trail = mix(vec3(0.48,0.39,0.29),vec3(0.67,0.59,0.43),patch * 0.80 + fine * 0.20);
	float track_grain = field_noise(location * .055) * .52 + field_noise(location * .27) * .32
		+ texture(cliff_grain,location * .38).g * .16;
	vec3 mountain_trail = mix(vec3(.37,.30,.22),vec3(.62,.50,.34),track_grain);
	mountain_trail *= .91 + fine * .13;
	trail = mix(trail,mountain_trail,highlands*.94);
	if (woodland > 0.02 && road_cover > 0.05) {
		float soil = field_noise(location * 0.95) * 0.63 + field_noise(location * 2.45) * 0.37;
		float fine_stone = texture(cliff_grain, location * 0.64).g;
		float chips = smoothstep(0.67, 0.86, soil*0.56 + fine_stone*0.44);
		vec3 forest_trail = trail * (0.77 + 0.29*soil + 0.12*fine_stone);
		forest_trail = mix(forest_trail, vec3(0.54, 0.50, 0.40), chips*0.72);
		trail = mix(trail, forest_trail, woodland);
	}
	trail = mix(trail,vec3(0.71,0.49,0.34)*(0.88+0.23*fine),iron_ore*0.83);
	trail = mix(trail, vec3(0.59,0.62,0.63),snow_line * 0.68);
	trail = mix(trail, color*vec3(1.09,1.06,1.02),max(dune,basalt)*.90);
	trail = mix(trail,mix(vec3(0.42,0.43,0.43),vec3(0.69,0.66,0.59),fine),packed_snow*.49);
	if (winter > 0.10 && road_cover > 0.07) {
		float grit = texture(cliff_grain, location*0.59).g;
		float powder = smoothstep(0.53,0.93,clover_patch*0.64+grit*0.36) * packed_snow;
		trail = mix(trail*mix(0.89,1.14,grit),snowdrifts,powder*0.79);
	}
	// Break up the road edge with metre-sized islands of grass. Use the
	// same continuous path across tile edges and at road junctions.
	float grit = pasture_noise(location*1.23);
	float wear = pasture_noise(location*.64+vec2(5.31,2.7));
	float grit_fade = 1.0-smoothstep(32.,102.,view_distance);
	float track = road_cover + (.12*(clover_patch-.5)+.26*(wear-.5)+.19*(grit-.5))*grit_fade;
	float grass_fringe = smoothstep(.30,.84,track);
	float soil_detail = (grit-.50)*.27 + (wear-.50)*.36 + (fine-.5)*.27;
	float chips = smoothstep(.70,.87,pasture_noise(location*6.15)) * smoothstep(.29,.73,wear);
	trail = mix(trail*vec3(.95,.87,.81),vec3(.57,.65,.77),packed_snow*.68);
	trail *= 1.+grit_fade*(soil_detail-.28*chips);
	float leaf_fleck = smoothstep(.59,.84,grit*.41 + pasture_noise(location*3.6)*.59);
	color *= 1.+grit_fade*(soil_detail*.5+leaf_fleck*.21);
	color += vec3(.076,.085,.035)*grass_mask*leaf_fleck*grit_fade;
	// A cool broken contact edge along the warm wheel track.
	float verge = smoothstep(.12,.38,track)*(1.-smoothstep(.4,.66,track));
	color *= 1.-vec3(.14,.10,.06)*verge*grass_mask*grit_fade;
	color = mix(color, trail, clamp(grass_fringe * track * 1.3,0.0,0.94));
	if (port_paving > 0.001) {
		vec3 slabs = harbor_paving(location,fine);
		float workshop = smoothstep(workshop_paving.x-1.5,workshop_paving.x+1.8,location.x)
			* (1.0-smoothstep(workshop_paving.y-1.0,workshop_paving.y+1.5,location.x))
			* (1.0-smoothstep(workshop_paving.w-.32,workshop_paving.w+1.1,abs(location.y-workshop_paving.z)));
		slabs = mix(slabs,slabs*vec3(1.14,1.04,.91)+vec3(.021,.009,.004),workshop);
		color = mix(color,garden_paving(location,slabs),smoothstep(0.10,0.90,port_paving+(patch-0.5)*0.14));
	}
	float moon_bank = moon_bank_reach(location);
	if (moon_bank>.002) {
		float depth = altitude-moon_quay_water;
		float wet = 1.0-smoothstep(-.32,.52,depth+patch*.37);
		vec3 scree = texture(cliff_grain,location*.66+vec2(altitude*.13,0.0)).rgb;
		float bed_joint = abs(fract(altitude*.71 + location.x*.07 + patch*.23)-.50);
		float strata_mask = smoothstep(.22,.49,bed_joint)*smoothstep(.30,.74,broad);
		vec3 rock = mix(vec3(.36,.43,.47),vec3(.55,.60,.61),fine*.63+broad*.33);
		rock *= (.79+scree*.38)*(1.0-.18*strata_mask);
		rock *= mix(vec3(1.0),vec3(.57,.74,.79),wet);
		float moss = smoothstep(.07,.66,depth)*smoothstep(.43,.86,patch+.13*broad);
		rock = mix(rock,vec3(.22,.32,.18)*(.83+.42*fine),moss*(1.0-.55*steepness));
		float slope = 1.0-smoothstep(.79,.98,terrain_normal.y);
		float shore = 1.0-smoothstep(.47,2.26,abs(depth));
		color = mix(color,rock,moon_bank*max(slope*.97,shore*.88));
	}
	// Let the far ridges settle into the sky color instead of ending as a hard terrain wall.
	float aerial_perspective = smoothstep(340.0, 1100.0, view_distance);
	float ridge_detail = smoothstep(0.24, 0.72, exposed_rock) * smoothstep(72.0, 170.0, altitude);
	vec3 mountain_haze = mix(vec3(0.48,0.63,0.71),vec3(0.58,0.63,0.77),lakeside);
	float haze_amount = mix(mix(0.32,0.13,ridge_detail),.52,lakeside*.64);
	color = mix(color, mountain_haze, aerial_perspective * haze_amount);
	float warm_valley_grass = thaw*winter*smoothstep(0.18,0.74,terrain_normal.y)*(1.0-road_cover*.82);
	color = mix(color,valley_grass,warm_valley_grass*.88);
	// Worn tracks melt first. Wind leaves warmer earth between drifts.
	float bare_track = smoothstep(.2,.82,road_cover)*(.72+.24*patch);
	vec3 frost = snowdrifts*(.78+.15*broad+.14*patch);
	color = mix(color,frost,packed_snow*(1.-bare_track));
	color = mix(color,trail*vec3(.73,.64,.55),packed_snow*bare_track*.81);
	float reef = 1.-smoothstep(.66,1.0,length((location-tidal_shelf)/vec2(65.,46.)));
	if (reef>.001) {
		vec3 sand = mix(vec3(.52,.41,.27),vec3(.86,.76,.52),grit*.44+wear*.56);
		color = mix(color,sand*(.88+.26*fine),reef*.92);
	}
	float paving = smoothstep(.08,.84,port_paving);
	float slick = smoothstep(.42,.79,wear*.44+clover_patch*.43+grit*.13)*paving*grit_fade;
	color *= 1.-.15*slick;
	ALBEDO = paint_gate_flagstones(location,color,fine);
	ROUGHNESS = mix(.95,.34,slick);
	SPECULAR = .08+.23*slick;
	// Project the existing nearby lights into wet paving. The reflected
	// image moves with the observer and breaks up on the individual slabs.
	if (lamp_count>0 && view_distance<42.) {
		vec3 eye = CAMERA_POSITION_WORLD;
		float h = max(.1,eye.y-altitude);
		float falloff = 1.-smoothstep(26.,42.,view_distance);
		float light = 0.;
		for (int i=0; i<lamp_count; i++) {
			vec4 lamp = lamp_pools[i];
			float rise = lamp.y-altitude;
			if (rise<.25 || rise>6.) continue;
			vec2 v = lamp.xz-eye.xz;
			vec2 axis = v/max(.01,length(v));
			vec2 delta = location-eye.xz-v*h/(h+rise);
			vec2 stretch = vec2(dot(delta,axis)*.22,dot(delta,vec2(axis.y,-axis.x)));
			stretch.y += .63*(grit-.5);
			float sheen = exp(-dot(stretch,stretch)*1.63) * (.12+.78*slick);
			float pool = exp(-dot(lamp.xz-location,lamp.xz-location)*.23);
			light += lamp.w*(sheen*(.07+.43*paving)+pool*.115);
		}
		EMISSION = vec3(1.,.48,.16)*light*falloff*(.39+.66*grit);
	}
}
