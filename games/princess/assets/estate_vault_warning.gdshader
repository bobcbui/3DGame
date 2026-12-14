shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

#include "res://games/princess/assets/estate_area_projection.gdshaderinc"
uniform float claw_age = -1.0;
uniform float rush_age = -1.0;
uniform float bloom_age = -1.0;
uniform vec2 claw_axis = vec2(0.0, 1.0);

void fragment() {
	vec2 offset = UV;
	float step_sq = dot(dash_step, dash_step);
	if (step_sq > 0.0) {
		float nearest = round(clamp(dot(offset, dash_step) / step_sq, -2.0, 2.0));
		offset -= nearest * dash_step;
	}
	float r = length(offset);
	float span = max(0.01, UV2.x - UV2.y);
	float d = r - UV2.y;
	float edge = min(UV2.x - r, UV2.y > 0.0 ? d : span);
	float aa = clamp(fwidth(r), 0.008, 0.11);
	if (outdoors && (edge < 0.0 || abs(ground_y - target_y) > 3.6)) { discard; }
	if (rush_age >= 0.0) {
		// UV stays continuous along the entire dash, even at disc seams.
		float t = clamp(rush_age/.36,0.,1.);
		float half_len = length(dash_step)*2.+span;
		float u = clamp(.5+.5*dot(UV,claw_axis)/half_len,0.,1.);
		float side = dot(UV,vec2(claw_axis.y,-claw_axis.x));
		float curl = .47*sin(9.42478*u-.4-1.14*t);
		float leaf = abs(side-curl);
		float glint = 1.-smoothstep(.0,.084+aa,leaf);
		float edge_flash = (1.-smoothstep(0.,.13+aa,edge))*(1.-smoothstep(.0,.36,t));
		float angle = atan(offset.y,offset.x+.0001);
		float lobe = .5+.5*cos(5.*angle+t*1.8);
		float petal = 1.-smoothstep(.19,.26+aa,r-lobe*(.20+.21*t));
		ALBEDO = mix(vec3(.98,.16,.023),vec3(1.,.93,.52),max(glint,.86*petal));
		ALPHA = max(.65*edge_flash,(max(.58*glint,.70*petal)+.08)*(1.-smoothstep(.0,.70,t-.30*u)));
	} else if (bloom_age >= 0.0) {
		// The petals open on the spent warning and dissolve from the centre.
		float t = smoothstep(0.,.51,bloom_age);
		float s = r/span;
		float a = atan(offset.y, offset.x + .00001);
		float lobe = .5+.5*cos(6.*a-.87*s);
		float contour = .33+.59*lobe;
		float spread = 1.-pow(1.-min(1.,bloom_age*4.),3.);
		float wave = 1.-smoothstep(.0,.064+aa,abs(s-.09-.87*spread));
		float line = 1.-smoothstep(.005,.029+aa,abs(s-contour*spread));
		float petal = 1.-smoothstep(-.07,.09,s-contour*spread);
		float gleam = max(wave,line)*(1.-t);
		float core = 1.-smoothstep(.01,.32+t,s);
		ALBEDO = mix(vec3(.34,.074,.78),vec3(.09,.61,.91),lobe);
		ALBEDO = mix(ALBEDO,vec3(.83,.98,1.),max(gleam,core));
		ALPHA = min(.94,max(gleam,.48*petal+.36*core))*(1.-smoothstep(.13+.68*s,1.,t));
	} else if (claw_age >= 0.0) {
		// The three gouges and their broken rim use the original footprint.
		float along = dot(offset,claw_axis);
		float side = dot(offset,vec2(claw_axis.y,-claw_axis.x));
		float w = side - .15 * along * along + .13;
		float line = abs(w - clamp(round(w/.31),-1.,1.)*.31);
		float taper = 1. - smoothstep(.25,1.32,abs(along));
		float gleam = 1. - smoothstep(.018*taper,.052*taper+aa,line);
		float ink = 1. - smoothstep(.063*taper,.155*taper+aa,line);
		float cut = smoothstep(along-.26,along+.45,.2+claw_age*13.)*taper;
		float edge_flash = (1. - smoothstep(.0,.083+aa,edge))*(1. - smoothstep(.03,.18,claw_age));
		ALBEDO = mix(vec3(.61,.25,.042),vec3(1.,.89,.53),max(gleam,edge_flash));
		ALPHA = max(.83*edge_flash,cut*(.41*ink+.55*gleam)*(1.-smoothstep(.11,.43,claw_age)));
	} else {
		float rim = 1.0 - smoothstep(0.035, 0.065 + aa, edge);
		float band = abs(d - progress * span);
		float sweep = 1.0 - smoothstep(0.012, 0.035 + aa, band);
		float wake = 1.0 - smoothstep(0.0, 0.34, band);
		float end = smoothstep(0.75, 1.0, progress);
		float angle = atan(offset.y, offset.x + 0.00001);
		// Eight inward points stay fixed while the thin wave travels out.
		float tooth = max(0.0, 1.0 - abs(fract(angle * 1.27324 + 0.5) - 0.5) * 10.0);
		float mark = (1.0 - smoothstep(0.04, 0.05 + aa, abs(edge - 0.105 - tooth * 0.17))) * tooth;
		float line = max(rim, mark);
		vec3 hot = enraged ? vec3(1.0, 0.22, 0.08) : vec3(1.0, 0.45, 0.13);
		vec3 tint = mix(element.rgb, hot, 0.25 + 0.44 * end);
		ALBEDO = mix(tint, hot, line * 0.68);
		ALBEDO = mix(ALBEDO, vec3(1.0, 0.9, 0.6), max(sweep, line * end * 0.75));
		ALPHA = min(0.96, 0.15 + wake * 0.12 + end * 0.10 + line * 0.78 + sweep * 0.54);
		// Keep the thin inner keyline wholly inside the danger area, even on
		// the inner rim. Sunlit grass and the travelling wave are both bright.
		if (outdoors) {
			float trim = 1.0 - smoothstep(0.068, 0.096 + aa * 1.45, edge);
			trim *= (1.0 - line) * (1.0 - sweep);
			ALBEDO = mix(ALBEDO, vec3(0.13, 0.035, 0.052), trim);
			ALPHA = max(ALPHA, trim * 0.68);
		}
	}
}
