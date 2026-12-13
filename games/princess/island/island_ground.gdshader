shader_type spatial;
render_mode specular_disabled;
#include "res://games/princess/island/island_paint.gdshaderinc"
uniform float sea_level = -0.08;
uniform sampler2D contact_map : hint_default_black, filter_linear, repeat_disable;
varying vec3 land;
varying float up;

void vertex() {
	land = VERTEX;
	up = NORMAL.y;
}

// A few flat stones sit flush with the dirt. The darker edge trails away
// from the sun. Filter out the smallest flecks before they start to crawl.
vec3 gravel(vec3 earth, vec2 p, float density) {
	vec2 id = floor(p);
	vec2 r = grain_hash(id);
	vec2 d = fract(p) - (0.30 + r * 0.40);
	d.y = d.y * 1.48 + d.x * (r.y - 0.5);
	float size = 0.035 + 0.139 * r.x * r.x;
	float edge = max(0.016, fwidth(p.x) + fwidth(p.y));
	float shape = max(length(d), abs(d.x + 0.33*d.y) * 1.24);
	float visible = step(r.y, density) * (1.0 - smoothstep(0.09,0.38,edge));
	float pebble = 1.0 - smoothstep(size-edge, size+edge, shape);
	float shade = 1.0 - smoothstep(size, size+0.05+edge, length(d-vec2(0.01,0.025)));
	vec3 chip = mix(earth * vec3(.78,.78,.85), vec3(.95,.88,.70), r.y + 0.14);
	chip += 0.075 * (1.0 - smoothstep(-size, 0.0, d.y));
	return mix(earth * (1.0 - visible * shade * 0.19), chip, visible * pebble);
}

void fragment() {
	vec2 p = land.xz;
	float cloud = grain(p * .79) - 0.5;
	float brush = grain(p * vec2(3.7, 6.1) + 2.0 * cloud) - 0.5;
	float fleck = grain(p * 21.5) - 0.5;
	float trail = UV.x + cloud * .44 + .17 * brush + .08 * fleck;
	float high = land.y - sea_level;
	float bank = high - 0.64 + cloud * .42 + brush * .11;
	float pasture = smoothstep(-.17, .26, bank) * smoothstep(-.25, .17, trail);
	vec3 turf = meadow_color(UV.y + cloud * .18);
	turf *= 0.94 + 0.11 * cloud + .10 * brush + .055 * fleck;
	turf = mix(turf, vec3(.70,.76,.35), .48 * (1.0 - smoothstep(-.04, .42, min(bank, trail))));
	vec3 earth = mix(vec3(.78, .59, .39), vec3(.96,.865,.65), .64 + .58*cloud + .18*brush);
	earth += .044 * brush + .028 * fleck;
	earth *= 1.0 - .085 * smoothstep(-.85,-.15,trail);
	earth = mix(earth, vec3(.91,.833,.65) + .10*brush + .04*fleck, 1.0 - smoothstep(.20,.93,high));
	earth *= mix(vec3(.73,.81,.83), vec3(1.0), smoothstep(.02,.32,high+.07*brush));
	if (pasture < 0.99) {
		earth = gravel(earth, p * vec2(2.2, 2.45), 0.16 + 0.35 * smoothstep(-.9,-.1,trail));
		earth = gravel(earth, p * 6.1, 0.28);
	}
	vec3 base = mix(earth, turf, pasture);
	float rock = 1.0 - smoothstep(.66,.84, up + .12*brush + .06*cloud);
	vec2 strata = vec2(p.x + p.y * .56, land.y * 2.5 - p.x * .47 + .4 * brush);
	vec3 slate = mix(vec3(.305,.394,.49), vec3(.68,.72,.71), clamp(up * .68 + cloud*.38 + .22 * grain(strata),0.,1.));
	slate += .11 * brush + .028 * fleck;
	base = mix(base, slate, rock);
	float occlusion = texture(contact_map, p / 60.0 + .5).r;
	base *= mix(vec3(1.0), vec3(.57,.69,.72), occlusion);
	ALBEDO = pigment(base);
	ROUGHNESS = 1.0;
}

void light() {
	float lit = smoothstep(-.14,.81,dot(NORMAL, LIGHT));
	DIFFUSE_LIGHT += mix(vec3(.24,.36,.48), vec3(1.0), lit) * LIGHT_COLOR * ATTENUATION * 0.63 / PI;
}
