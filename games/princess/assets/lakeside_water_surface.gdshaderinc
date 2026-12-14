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

#include "res://engine/rendering/landscape/painted_horizon.gdshaderinc"
#ifdef LAKE_COVE_SURFACE
uniform vec4 cove_bounds;
#endif

// The walking mesh splits each four-metre cell across its east/south
// diagonal. Bilinear filtering would push foam inland on a convex bank.
float shelf_depth(vec2 uv) {
	ivec2 last = textureSize(lake_depth,0) - ivec2(1);
	vec2 grid = uv*vec2(last);
	ivec2 cell = min(ivec2(grid),last-ivec2(1));
	vec2 f = grid-vec2(cell);
	float diagonal = 1.-f.x-f.y;
	float corner = texelFetch(lake_depth,cell + ivec2(diagonal < 0. ? 1 : 0),0).r;
	float east = texelFetch(lake_depth,cell + ivec2(1,0),0).r;
	float south = texelFetch(lake_depth,cell + ivec2(0,1),0).r;
	return corner*abs(diagonal) + east*min(f.x,1.-f.y) + south*min(f.y,1.-f.x);
}

void vertex() {
	surface = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	river_extents = UV;
}

void fragment() {
	vec2 p = surface.xz;
	vec2 lake_uv = (p-lake_origin)/lake_extent;
	bool in_survey = all(greaterThanEqual(lake_uv,vec2(0.))) && all(lessThanEqual(lake_uv,vec2(1.)));
	float depth = in_survey ? shelf_depth(lake_uv) : 6.;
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
	// The river has a sloping waterline and two sampled bank distances.
	// Its geometric edge is a better shore mask than the lake depth map.
	float river = smoothstep(-2410.,-2360.,p.y)*(1.-smoothstep(-1320.,-1270.,p.y));
	float river_x = -185. + 173.*sin((p.y+1350.)*.0045) + 91.*sin((p.y+1100.)*.009);
	float offset = p.x-river_x;
	float bank = max(0.,min(offset+river_extents.x, river_extents.y-offset));
	depth = mix(depth, .82*smoothstep(.0,4.6,bank),river);
	vec4 wind = estate_wind(p,TIME,river);
	float broad = sin(dot(p,vec2(.23,.17))+TIME*.47+wind.x*1.4);
	float swell = sin(dot(p,vec2(-.31,.36))-TIME*.63+wind.x*1.8);
	vec3 normal = normalize(vec3(.033*broad+.089*(wind.z-.5)+.042*(wind.y-.5),
		1.,.034*swell+.131*(wind.y-.5)-.059*(wind.z-.5)));
	vec3 eye = CAMERA_POSITION_WORLD-surface;
	vec3 view_direction = normalize(eye);
	float fresnel = pow(1.-clamp(dot(normal,view_direction),0.,1.),3.1);
	float local = 1.-smoothstep(54.,192.,length(eye));
	float resolved = 1.-smoothstep(.21,1.10,length(fwidth(p)));
	float shallows = 1.-smoothstep(.16,4.35,depth);
	float shelf = 1.-smoothstep(.04,1.38,depth);
	float beach = 1.-smoothstep(.0,.34,depth);

	// Pale sand, a turquoise swimming shelf and a blue open lake. The
	// transparency follows the bed instead of the rectangular cove mesh.
	vec3 deep = mix(vec3(.017,.070,.146),vec3(.027,.284,.503),daylight);
	vec3 lagoon = mix(vec3(.034,.205,.257),vec3(.061,.554,.588),daylight);
	vec3 water = mix(deep,lagoon,shallows);
	water = mix(water,vec3(.14,.713,.608),shelf*daylight*.72);
	water = mix(water,vec3(.46,.752,.633),beach*daylight*.68);
	water += vec3(.035,.045,.038)*island*shallows*daylight;
	water *= 1. + .16*(wind.x-.5) + .087*(wind.y-.5) + .028*broad;
	float facets = .60*wind.y + .40*wind.z;
	float sheen = smoothstep(.60,.76,facets+.037*swell)*local;
	float glitter = smoothstep(.747,.858,facets+.061*broad)*local;
	float foam = estate_shore(mix(depth,bank*.23,river),wind,TIME);
	float net = wind.w*shallows*local*(1.-fresnel);
	water += vec3(.095,.156,.137)*net*daylight;
	vec3 sky = mix(vec3(.135,.25,.46),vec3(.51,.73,.91),daylight);
	vec3 reflected = reflect(-view_direction,normal);
	// Small wavelets still catch glints. Reflect the painted mountains
	// with a gentler slope and lose detail where a pixel spans many waves.
	vec3 horizon = reflect(-view_direction,normalize(mix(vec3(0.,1.,0.),normal,.46)));
	sky = mix(sky,painted_landscape(horizon),daylight*(.17 + .39*resolved));
	water = mix(water,sky,fresnel*.66);
	water = mix(water,vec3(.69,.90,.96),sheen*(.09+.10*fresnel)*daylight);
	vec3 froth = mix(vec3(.30,.52,.64),vec3(.82,.966,.948),daylight);
	water = mix(water,froth,foam*.88);

	float sun = max(0.,dot(reflected,sun_direction));
	float moon = max(0.,dot(reflected,moon_direction));
	float sun_path = (.5*pow(sun,88.)+.18*pow(sun,23.))*daylight;
	float moon_path = pow(moon,84.)*(1.-daylight)*smoothstep(0.,.15,moon_direction.y);
	vec3 gleam = vec3(1.,.89,.66)*sun_path*(.12+.88*sheen);
	gleam += vec3(.42,.69,1.)*moon_path*(.09+.41*sheen);
	gleam += vec3(.68,.87,1.)*glitter*mix(.164,.52,daylight);
	gleam += (vec3(.014,.070,.137)+vec3(.013,.052,.052)*shallows
		+ vec3(.041,.095,.143)*fresnel + vec3(.12,.225,.27)*foam)*(1.-daylight);
	float clarity = .485;
#ifdef LAKE_COVE_SURFACE
	vec2 inner = min(p-cove_bounds.xy,cove_bounds.zw-p);
	clarity += .105*smoothstep(0.,7.,min(inner.x,inner.y));
#endif
	float transmission = clarity*(1.-smoothstep(.12,2.78,depth))*(1.-.85*fresnel)*local;
	transmission *= (1.-.75*foam)*(1.-.6*glitter)*mix(.65,1.,daylight);
	ALPHA = 1.-transmission;
	float outer_lake = p.y>58.9 ? 1.-smoothstep(-654.9,-491.,p.x) : 0.;
	ALBEDO = water*(1.-outer_lake);
	EMISSION = gleam*(1.-outer_lake);
	if (outer_lake > .001) {
		EMISSION += atlas_water_color(surface,CAMERA_POSITION_WORLD,2.,daylight,sun_direction,moon_direction,TIME)*outer_lake;
	}
	ROUGHNESS = mix(.52,.70,shallows);
	SPECULAR = .08*(1.-outer_lake);
	NORMAL = normalize((VIEW_MATRIX*vec4(normal,0.)).xyz);
}
