shader_type spatial;
render_mode specular_disabled, world_vertex_coords;
#include "res://games/cultivation/assets/meadow_light.gdshaderinc"
varying vec2 field;
varying float elevation;
uniform sampler2D ground_trails : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform bool has_ground_trails = false;
uniform bool frontier_trails = false;
uniform bool frontier_crags = false;
uniform bool frontier_horizon = false;
uniform vec4 near_frontier;
uniform bool alpine_range = false;
uniform sampler2D terrain_pigment : filter_linear, repeat_disable;
uniform sampler2D terrain_masks : filter_linear, repeat_disable;
uniform bool outcrop = false;
uniform bool bare_slate = false;
uniform bool paving = false;
uniform bool trail_treads = false;
uniform sampler2D limestone : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D turf_paint : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D snow_paint : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D trail_earth : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D survey : filter_linear, repeat_disable;
uniform vec4 survey_rect;
uniform sampler2D sect_footpaths : hint_default_black, filter_linear, repeat_disable;
uniform vec4 sect_path_rect;
varying vec3 slope_normal;
uniform float trail_origin = -96.0;
uniform float trail_span = 192.0;
void vertex() {
	field = VERTEX.xz;
	elevation = VERTEX.y;
	slope_normal = NORMAL;
	if (alpine_range && !outcrop) {
		vec2 cell = (field - survey_rect.xy)/survey_rect.zw;
		COLOR = vec4(textureLod(terrain_pigment,cell,0.0).rgb, 1.0);
		vec3 mask = textureLod(terrain_masks,cell,0.0).rgb;
		UV = mask.rg;
		UV2 = vec2(mask.b,0.5);
	}
}
void fragment() {
	if (frontier_horizon && all(greaterThanEqual(field,near_frontier.xy)) && all(lessThan(field,near_frontier.xy+near_frontier.zw))) { discard; }
	snow_cover = 0.0;
	// Groups of broad, soft brush marks carry the grass color past its geometry range.
	vec2 p = field * vec2(0.86, 1.16);
	float wash = sin(0.88 * p.x + 1.4 * sin(0.63 * p.y)) * cos(0.50 * p.y - 0.37 * p.x);
	float stroke_phase = 5.0 * p.y + 2.1 * p.x + sin(2.3 * p.x);
	float strokes = sin(stroke_phase) * cos(0.92 * p.x - 0.76 * p.y);
	strokes *= 1.0 - smoothstep(.30, 1.5, fwidth(stroke_phase));
	float verge = smoothstep(1.1, 2.9, abs(field.x + 4.0 * sin(0.08 * field.y)));
	vec3 hue = mix(vec3(0.96, 1.01, 1.025), vec3(1.065, 1.02, 0.94), 0.5 + 0.5 * wash);
	vec3 grass = COLOR.rgb * mix(vec3(1.0), hue * (0.98 + 0.052 * wash + 0.016 * strokes), verge);
	vec2 distortion = vec2(sin(field.y*.17 + .7*sin(field.x*.21)), sin(field.x*.14-field.y*.08));
	vec2 turf_uv = field * .205 + distortion * .10;
	vec3 leaves = texture(turf_paint, turf_uv).rgb;
	float clearing = .5 + .5 * sin(field.x*.12 + sin(field.y*.15)) * cos(field.y*.095-field.x*.045);
	leaves = mix(vec3(dot(leaves,vec3(.30,.58,.12))),leaves,.78);
	leaves *= mix(vec3(.75,.81,.83), vec3(.99,.89,.85), clearing);
	grass = mix(grass, leaves, .71);
	float turf = 1.0;
	float hollow = alpine_range && !outcrop ? UV.x : 0.0;
	// Sheltered hollows carry cooler grass. Dry shoulders have short, faded turf.
	vec3 turf_tint = mix(vec3(.82,.87,.84),vec3(.60,.82,.83),smoothstep(.12,.56,hollow));
	grass *= turf_tint;
	if (frontier_trails) {
		vec3 highland = grass * vec3(.81,.89,.95);
		vec3 wastes = mix(grass * vec3(.65,.58,.71), COLOR.rgb * vec3(.50,.42,.57), .35);
		grass = mix(grass, highland, smoothstep(.34,.66,UV.y));
		grass = mix(grass, wastes, smoothstep(.75,.94,UV.y));
	}
	vec3 earth = texture(trail_earth, field*.315+distortion*.085).rgb;
	float crumbs = dot(earth,vec3(.30,.56,.14));
	earth *= mix(vec3(.87,.86,.85),vec3(1.04,.99,.92),clearing);
	if (has_ground_trails || frontier_trails) {
		float trail = frontier_trails ? UV.x : texture(ground_trails, (field - vec2(trail_origin)) / trail_span).r;
		vec3 soil = earth;
		// Keep the compacted middle quiet, and break up the softer grass/soil boundary.
		float flecks = sin(field.x * 17.1 + sin(field.y * 8.3)) * cos(field.y * 14.6 - field.x * 3.9);
		float verge_noise = (0.12 * strokes + 0.065 * flecks) * (1.0 - abs(2.0 * trail - 1.0));
		float worn = smoothstep(0.12, 0.92, trail + verge_noise);
		soil *= 1.0 + 0.025 * flecks * (1.0 - smoothstep(0.035, 0.14, fwidth(field.x) + fwidth(field.y)));
		grass = mix(grass, soil, worn * 0.95);
		turf -= worn;
	}
	vec3 sand = vec3(0.65, 0.60, 0.44) * (0.95 + strokes * 0.045);
	vec3 bed = mix(vec3(0.22, 0.34, 0.33), sand, smoothstep(-3.5, -2.16, elevation));
	float shore = smoothstep(-2.06, -1.71, elevation);
	if (alpine_range || frontier_crags) {
		vec3 n = normalize(slope_normal);
		float top = max(n.y, 0.0);
		float stone_mask = 1.0-smoothstep(.47,.86,top + .044*wash);
		if (outcrop) {
			shore = 1.0;
			stone_mask = 1.0 - .62*smoothstep(.77,.97,top) * (.65+.35*clearing);
		}
		vec3 pos = vec3(field.x,elevation,field.y);
		// Place the same stratum upright on both cliff axes. Warp its course at the
		// scale of the hillside before sampling so the ledges cross mesh boundaries.
		vec3 warp = pos + vec3(1.1*distortion.x,1.3*sin(field.x*.09+field.y*.12),1.1*distortion.y);
		vec3 weights = pow(abs(n), vec3(5.0));
		weights /= max(dot(weights,vec3(1.0)),.001);
		// Let the strata bend across each scar instead of repeating a straight diagonal.
		vec2 shift = vec2(.22*sin(field.y*.046+field.x*.037),.16*cos(elevation*.067+field.y*.059));
		vec3 rock = texture(limestone, warp.zy * vec2(.052,-.061)+shift).rgb * weights.x
				  + texture(limestone, warp.xz * .078+shift).rgb * weights.y
				  + texture(limestone, warp.xy * vec2(.057,-.061)+shift).rgb * weights.z;
		// Dipping beds cross the whole rock face, while turf gathers on the benches.
		float bed_warp = 1.08*sin(.068*field.x+.075*field.y) + .53*sin(.15*field.y-.092*field.x);
		float bed_phase = elevation*.33 + field.x*.13 - field.y*.082 + bed_warp;
		float beds = sin(bed_phase) * .62 + sin(bed_phase*.47+1.3) * .38;
		float shelves = smoothstep(.14,.74,beds);
		float basin = sin(.125*field.x+.060*field.y) * cos(.093*field.y-.074*field.x);
		vec3 slate = mix(vec3(.172,.230,.255), vec3(.315,.337,.316), .31 + .46*shelves + .13*basin);
		rock = mix(slate, rock * vec3(.77,.83,.86), .48);
		rock *= 1.0 - .14*smoothstep(.55,.91,sin(bed_phase+1.0))*(1.0-.42*top);
		float damp = (1.0-smoothstep(-1.5,11.0,elevation)) * (1.0-smoothstep(12.0,31.0,length(field-vec2(8.,-192.))));
		float bank_turf = (1.0-smoothstep(31.0,68.0,elevation))*smoothstep(.21,.70,top);
		float ledge = max(shelves*smoothstep(.35,.81,top),bank_turf*.62) * smoothstep(-.80,.28,basin + .25*wash);
		stone_mask = max(stone_mask,.42*shelves*(1.0-smoothstep(.66,.90,top)));
		rock = mix(rock,rock*vec3(.68,.96,.72),ledge*.76);
		rock *= mix(vec3(1.0),vec3(.59,.77,.74),damp*.68);
		vec3 dry_turf = mix(rock*vec3(.71,.90,.75),grass,.58);
		grass = mix(grass,dry_turf,(1.0-smoothstep(.56,.94,top))*.74);
		grass = mix(grass,rock,stone_mask);
		float snow = 0.0;
		vec3 powder = vec3(0.0);
		float frost = smoothstep(73.0,89.0,elevation);
		if (elevation > 72.0) {
			// Northwest wind scours exposed ribs; recessed slopes hold a deeper blanket.
			vec2 snow_uv = field*.24 + distortion*.067;
			vec3 paint = texture(snow_paint,snow_uv).rgb;
			float swale = sin(.27*field.x+.17*field.y+1.5*distortion.y)
					+ .47*sin(field.y*.47-field.x*.15);
			float lee = dot(n,normalize(vec3(.68,0.0,-.73)));
			float deposit = elevation - 79.0 + 3.8*swale + 3.9*lee + 3.0*hollow;
			snow = smoothstep(-3.0,8.0,deposit)*smoothstep(.18,.79,top+lee*.12+.055*wash);
			vec2 fin = field - vec2(-38.9,-154.6);
			float line = dot(fin,vec2(-.69,.72))+5.2+.13*dot(fin,vec2(.72,.69));
			float chute = (1.0-smoothstep(1.,3.5,abs(line)))*(1.0-smoothstep(4.,13.,abs(dot(fin,vec2(.72,.69)))));
			snow = max(snow,.86*chute*smoothstep(.18,.65,top));
			vec2 saddle=field-vec2(-49.5,-156.3);
			float lee_gully=exp(-pow(abs(saddle.x+.34*saddle.y)/3.1,2.)-pow(abs(saddle.y)/6.8,2.));
			snow=max(snow,.87*lee_gully*smoothstep(.35,.80,top));
			if (bare_slate) { snow *= .12; }
			float chips = clamp(dot(rock,vec3(.28,.56,.16)),.10,.84);
			vec3 scree = mix(rock*vec3(.68,.72,.78),earth*vec3(.56,.62,.68),.23+.15*wash);
			grass = mix(grass,scree,frost*(.74+.25*stone_mask));
			if (bare_slate) { grass = rock*vec3(.67,.74,.80); }
			float sky = clamp(.54+.37*top+.20*lee-.29*hollow,0.0,1.0);
			powder = paint * mix(vec3(.55,.63,.72),vec3(.76,.78,.79),sky);
			powder *= 1.0 + .12*(chips-.40);
			grass = mix(grass,powder,snow);
			snow_cover = snow;
		}
		turf = (1.0-stone_mask)*(1.0-snow);
		if (alpine_range && !outcrop) {
			float trail = texture(survey,(field-survey_rect.xy)/survey_rect.zw).b * 63.75;
			float grass_edge = .10*wash+.06*strokes + clamp((crumbs-.45)*1.65,-.19,.18);
			float width = .18*sin(field.x*.49 + sin(field.y*.34))+.12*cos(field.y*.77);
			float court_edge=length(max(abs(field-vec2(-62.,-214.))-vec2(12.,13.),vec2(0.)));
			float wild = smoothstep(6.,32.,court_edge);
			width += .45*(UV2.x*2.0-1.0);
			float worn = (1.0-smoothstep(mix(1.23,.53,wild)+width,mix(2.10,1.40,wild)+width,trail+grass_edge))*smoothstep(.63,.90,top);
			worn *= smoothstep(0.,4.,court_edge);
			vec2 court_uv=(field-sect_path_rect.xy)/max(sect_path_rect.zw,vec2(1.0));
			if (all(greaterThan(court_uv,vec2(0.0))) && all(lessThan(court_uv,vec2(1.0)))) {
				float wear=texture(sect_footpaths,court_uv).r;
				worn=max(worn,smoothstep(.02,.96,wear+.13*(strokes-.5))*smoothstep(.64,.88,top));
			}
			vec3 soil = earth * mix(vec3(.90,.95,.98),vec3(1.03,1.0,.96),1.0-hollow);
			grass *= mix(vec3(1.0),vec3(.82,.91,.94),smoothstep(.16,.62,hollow));
			// The walked line compacts sooner than the deep banks. Shale flecks
			// stay visible between patches of trampled, colder blue-grey snow.
			float packed = smoothstep(.18,.78,snow + .20*frost + .24*(crumbs-.48));
			vec3 track = mix(soil,powder*vec3(.71,.76,.83)*(.78+.39*crumbs),packed);
			track = mix(track,soil*vec3(.87,.90,.93),smoothstep(.54,.96,UV2.x)*.38*(1.0-snow));
			grass = mix(grass,track,worn);
			turf *= 1.0-worn;
			float gravel = smoothstep(.04,.82,UV.y);
			vec3 streambed=mix(earth*vec3(1.18,1.06,.82),rock*vec3(.73,.76,.69),smoothstep(.44,.68,crumbs+.09*wash));
			grass=mix(grass,streambed,gravel);
			float damp_edge=smoothstep(.04,.42,UV.y)*(1.0-smoothstep(.56,.95,UV.y))*smoothstep(.50,.87,top);
			grass=mix(grass,vec3(.13,.24,.115)*(.82+.43*crumbs),damp_edge*(.53+.22*wash));
			turf *= 1.0-gravel;
		}
	}
	if (paving) {
		vec3 chalk=texture(limestone,field*.42+vec2(.17,.32)).rgb;
		grass=mix(COLOR.rgb,chalk*vec3(.84,.85,.78),.46) * (.78+.24*COLOR.rgb);
		if (trail_treads) {
			float cover = (1.0-smoothstep(.18,.77,UV.x + .19*wash)) * .62;
			grass = mix(grass * vec3(.90,.99,1.04),earth,cover);
		}
		turf=0.0;
	}
	meadow_cover = turf * shore;
	vec3 ground_color = meadow_skylight(mix(bed, grass, shore), meadow_cover);
	if (alpine_range) {
		float view_distance = distance(CAMERA_POSITION_WORLD,vec3(field.x,elevation,field.y));
		float aerial = smoothstep(63.0,235.0,view_distance);
		float valley = (1.0-smoothstep(11.0,67.0,elevation)) * aerial;
		ground_color = mix(ground_color, ground_color*vec3(.78,.94,1.13), aerial*.66);
		ground_color = mix(ground_color,vec3(.28,.41,.49),valley*.19);
	}
	ALBEDO = ground_color;
	ROUGHNESS = 1.0;
}
