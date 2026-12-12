shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "res://games/sdf/island_paint.gdshaderinc"

// Project each finish in its own local coordinates so the door grain rotates
// with the door, and the beams share one instanced, metre-scaled material.
uniform int kind : hint_enum("Stone", "Plaster", "Roof", "Door", "Lantern", "Joinery") = 0;
uniform vec2 leaf_size = vec2(1.45, 2.34);
varying vec3 timber;
varying vec3 axes;
varying vec3 p;
varying vec3 facing;
const vec3 brass = vec3(.89, .646, .314);

void vertex() {
	p = VERTEX;
	facing = NORMAL;
	timber = INSTANCE_CUSTOM.rgb;
	axes = vec3(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz),length(MODEL_MATRIX[2].xyz));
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
	float rail = min(abs(pos.y-.23*leaf_size.y),abs(pos.y-.80*leaf_size.y));
	float rim = min(min(u,leaf_size.x-u),min(pos.y,leaf_size.y-pos.y));
	vec3 result = mix(wood,vec3(.128,.143,.170),fill(min(rail-.084,rim-.048),aa));
	float studs = length(vec2((fract(plank)-.5)*.22,rail));
	result = mix(result,brass,fill(studs-.024,aa));
	vec2 latch = vec2(u-leaf_size.x+.18,pos.y-min(1.20,.54*leaf_size.y));
	result = mix(result,vec3(.11,.10,.117),fill(max(abs(latch.x)-.076,abs(latch.y)-.117),aa));
	result = mix(result,brass,fill(abs(length(latch+vec2(0.,.07))-.069)-.014,aa));
	return result;
}

vec3 plaster(vec2 uv) {
	return vec3(.91,.825,.662)*(.89+.14*grain(uv*1.8)+.048*grain(uv*9.7));
}

// Inset panes, crossbars and painted wooden shutters on the plaster faces.
vec3 casement(vec3 wall, vec2 uv, float aa) {
	vec2 q = abs(uv);
	float aperture = max(q.x-.58,q.y-.78);
	float shutters = max(q.x-.97,q.y-.73);
	vec3 shutter = vec3(.207,.346,.31)*(.87+.18*grain(uv*vec2(30.,2.)));
	shutter *= 1.-.36*fill(.45-abs(fract(uv.x*8.)-.5),aa*8.);
	shutter *= 1.-.36*fill(abs(q.y-.48)-.052,aa);
	wall = mix(wall,shutter,fill(shutters,aa));
	vec3 glass = mix(vec3(.18,.29,.33), vec3(.54,.73,.74),smoothstep(-.8,1.,uv.y));
	glass += .17*fill(abs(uv.x-uv.y*.45+.16)-.063,aa);
	float mullion = min(q.x-.032,abs(q.y-.254)-.029);
	vec3 oak_frame = vec3(.298,.17,.112);
	vec3 window = mix(glass,oak_frame,fill(min(mullion,-aperture-.094),aa));
	return mix(wall,window,fill(aperture,aa));
}

void fragment() {
	float aa = max(.003,length(fwidth(p))*.42);
	vec3 n = abs(normalize(facing));
	vec2 plane = n.z > n.x ? p.xy : p.zy;
	vec3 color;
	if (kind == 5) {
		vec3 board = p*axes;
		vec2 fibre = axes.x>max(axes.y,axes.z) ? vec2(board.x,board.y+board.z)
			: (axes.y>axes.z ? vec2(board.y,board.x+board.z) : vec2(board.z,board.x+board.y));
		color = timber*(.82+.31*grain(fibre*vec2(1.7,27.)+grain(fibre*3.2)));
	} else if (kind == 4) {
		color = vec3(1.,.71,.32);
		EMISSION = pigment(color)*.48;
	} else if (kind == 3) {
		color = oak(p.xy,aa);
	} else if (kind == 2) {
		if (n.z>.68) {
			color = plaster(p.xy);
			if (p.y>.46 || abs(p.x)>2.4) {
				vec2 q = abs(vec2(abs(p.x)-.77,p.y-1.37));
				float frame = max(q.x-.47,q.y-.73);
				color = mix(color,vec3(.30,.17,.11),fill(frame,aa));
				color = mix(color,mix(vec3(.185,.292,.32),vec3(.487,.674,.69),smoothstep(.65,2.06,p.y)),fill(max(frame+.089,.048-min(q.x,q.y)),aa));
			}
		} else if (facing.y<0.) {
			color = vec3(.34,.19,.114);
		} else {
			vec2 tile = vec2(p.z,p.x*1.2);
			color = courses(tile,vec2(.33,.26),vec3(.71,.312,.19),aa);
			color *= .9+.15*smoothstep(0.,.75,fract(tile.y/.26));
		}
	} else if (kind == 1) {
		color = plaster(plane);
		if (p.y<.65) {
			color = courses(plane,vec2(.53,.27),vec3(.59,.515,.425),aa);
		} else if (n.y<.6 && (abs(p.x)>4.56 || abs(p.z)>3.48)) {
			color = casement(color,vec2(abs(plane.x)-(n.z>n.x?2.92:1.86),p.y-1.85),aa);
		}
		color *= .81+.19*smoothstep(0.,.62,4.24-p.y);
	} else {
		if (n.y>.75) plane = p.xz;
		color = courses(plane,vec2(.61,.29),vec3(.66,.576,.46),aa);
		if (n.y>.75 && abs(p.x)<7.0 && p.z<7.) {
			vec3 path = courses(p.xz,vec2(.72,.47),vec3(.814,.723,.58),aa);
			float lawn = min(abs(p.x)-1.65,min(6.3-abs(p.x),min(p.z-1.37,6.36-p.z)));
			color = mix(path,meadow_color(grain(p.xz*.83)),smoothstep(0.,.14,lawn));
		}
	}
	ALBEDO = pigment(color);
	ROUGHNESS = .91;
}
