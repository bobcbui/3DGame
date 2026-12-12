shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "res://games/sdf/island_paint.gdshaderinc"

// Local projection keeps the wood attached to a turning door leaf and keeps
// masonry courses aligned across the overlapping SDF walls and turrets.
uniform int kind : hint_enum("Rampart", "Tower", "Hall", "Roof", "Door", "Lantern") = 0;
uniform vec2 leaf_size = vec2(1.45, 3.6);
varying vec3 p;
varying vec3 facing;
const vec3 brass = vec3(.89, .646, .314);

void vertex() {
	p = VERTEX;
	facing = NORMAL;
}

float fill(float field, float aa) {
	return 1.0 - smoothstep(-aa,aa,field);
}

vec3 courses(vec2 uv, vec2 span, vec3 color, float aa) {
	vec2 cell = uv / span;
	cell.x += .5 * mod(floor(cell.y), 2.);
	float tone = grain_hash(floor(cell)).x;
	vec2 d = (.5-abs(fract(cell)-.5))*span;
	float edge = min(d.x,d.y);
	float joints = fill(edge-.012, aa) * (1.0-smoothstep(.025,.09,aa));
	float lip = (1.-smoothstep(.012,.045+aa,d.y)) * sign(fract(cell.y)-.5);
	float brush = grain(uv*3.4 + tone*.4)*.10 + grain(uv*12.3)*.036;
	return color * (.82 + .15*tone + brush + .10*lip - .28*joints);
}

vec3 oak(vec2 pos, float aa) {
	float u = abs(pos.x);
	float strips = round(leaf_size.x * 4.5);
	float plank = u / leaf_size.x * strips;
	float tint = grain_hash(vec2(floor(plank),sign(pos.x))).x;
	float fibre = grain(vec2(u*34.,pos.y*1.7) + grain(pos*3.)*1.7);
	vec3 wood = mix(vec3(.248,.127,.111),vec3(.54,.324,.177),.29+.35*tint+.32*fibre);
	wood *= 1. - .36*fill(.5-abs(fract(plank)-.5)-.023,aa*strips);
	float rail = min(abs(pos.y-.51),abs(pos.y-leaf_size.y+.46));
	float rim = min(min(u,leaf_size.x-u),min(pos.y,leaf_size.y-pos.y));
	vec3 result = mix(wood,vec3(.128,.143,.170),fill(min(rail-.084,rim-.048),aa));
	float studs = length(vec2((fract(plank)-.5)*.22,rail));
	result = mix(result,brass,fill(studs-.024,aa));
	vec2 latch = vec2(u-leaf_size.x+.216,pos.y-1.34);
	result = mix(result,vec3(.11,.10,.117),fill(abs(latch.x)+abs(latch.y)-.214,aa));
	result = mix(result,brass,fill(abs(length(latch)-.102)-.023,aa));
	return result;
}

vec3 standard(vec3 wall, vec2 pos, float aa) {
	vec2 b = vec2(abs(abs(pos.x)-3.43),pos.y-4.80);
	float hem = .85 * b.x - b.y - 2.61;
	float banner = max(b.x-.57,max(hem,b.y-1.81));
	vec3 cloth = mix(vec3(.077,.189,.32),vec3(.19,.36,.53),.5+.38*cos(b.x*18.7));
	float braid = min(abs(b.x-.48),abs(hem+.16));
	float badge = abs(b.x+abs(b.y)*.52-.32);
	float star = sqrt(b.x)+sqrt(abs(b.y)*.49)-.54;
	cloth = mix(cloth,brass,fill(min(braid-.022,min(badge-.025,star)),aa));
	return mix(wall,cloth,fill(banner,aa));
}

void fragment() {
	float aa = max(.003, length(fwidth(p))*.42);
	vec3 n = abs(normalize(facing));
	vec2 plane = n.z > n.x ? p.xy : p.zy;
	if (n.y > .75) plane = p.xz;
	vec3 stone = vec3(.47,.532,.612);
	vec3 color;
	if (kind == 5) {
		color = vec3(1.,.69,.264);
		EMISSION = pigment(color)*.57;
	} else if (kind == 4) {
		color = oak(p.xy,aa);
	} else if (kind == 3) {
		color = courses(vec2(p.z,p.x*1.12),vec2(.44,.28),vec3(.172,.316,.44),aa);
	} else {
		if (kind == 1) {
			vec2 spoke = p.xz - sign(p.xz)*vec2(7.25);
			plane = vec2(atan(spoke.y,spoke.x)*1.12,p.y);
		}
		color = courses(plane,vec2(.82,.375),kind == 2 ? vec3(.66,.598,.498) : stone,aa);
		if (kind == 1 && p.y>8.93) {
			color = courses(plane,vec2(.40,.27),vec3(.165,.285,.427),aa);
			if (p.y>11.35 || abs(p.y-9.06)<.055) color = brass;
		} else if (n.y < .75) {
			float trim = min(abs(p.y-.98), abs(p.y-7.30));
			color *= 1.-.25*fill(trim-.18,aa);
			color *= 1.+.40*fill(abs(trim-.158)-.036,aa);
			color *= .68+.32*smoothstep(.55,2.,p.y);
			if (kind == 0 && p.z>7.0 && n.z>.65) {
				float frame = max(abs(p.x)-1.45,p.y-4.30);
				vec3 keystone = courses(plane,vec2(.71,.483),vec3(.68,.666,.611),aa);
				color = mix(color,keystone,fill(frame-.36,aa));
				color *= 1.-.22*fill(abs(frame-.38)-.028,aa);
				color = standard(color,p.xy,aa);
				vec2 crest = abs(p.xy-vec2(0.,5.94));
				float seal = crest.x + crest.y*.78;
				color = mix(color,vec3(.14,.233,.351),fill(seal-.73,aa));
				color = mix(color,brass,fill(min(abs(seal-.66)-.035,sqrt(crest.x)+sqrt(crest.y*.78)-.67),aa));
			} else if (p.y<7.0 && kind != 2) {
				vec2 slit = vec2(abs(mod(plane.x+1.76,3.52)-1.76),p.y-4.65);
				float inset = max(slit.x-.19,abs(slit.y)+.65*slit.x-.79);
				color = mix(color,vec3(.60,.601,.564),fill(inset-.104,aa));
				color = mix(color,vec3(.098,.156,.229),fill(inset,aa));
			}
		}
	}
	ALBEDO = pigment(color);
	ROUGHNESS = .91;
}
