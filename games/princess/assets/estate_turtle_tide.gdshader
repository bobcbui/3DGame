shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://games/princess/assets/estate_area_projection.gdshaderinc"
uniform float age = -1.0;

// Never paint the inside of an annular attack. Both the current and
// the receding foam use the same horizontal metres as MovePattern.covers.
void fragment() {
	float r = length(UV);
	float span = UV2.x-UV2.y;
	float d = r-UV2.y;
	float edge = min(span-d,UV2.y>0.?d:span);
	float aa = clamp(fwidth(r),.009,.096);
	if (edge<0. || (outdoors && abs(ground_y-target_y)>3.6)) { discard; }
	float a = atan(UV.y,UV.x+.00001);
	float q = d/span;
	float clock = age<0. ? progress : 1.+age;
	float ripples = sin(a*9.-clock*6.+r*3.)*.56 + sin(a*17.+r*4.+clock*8.)*.31;
	float scales = abs(fract(a*(12./TAU)+.5)-.5);
	float curl = .18+.13*(1.-4.*scales*scales);
	if (age<0.) {
		// Both lines stay inside danger. The scallops mark which side
		// of the boundary is about to break even on a bright bank.
		float lip = 1.-smoothstep(.037,.069+aa,edge);
		float trim = 1.-smoothstep(.078,.107+aa,edge);
		float crest = (1.-smoothstep(.009,.026+aa,abs(edge-curl))) * (1.-smoothstep(.32,.49,scales));
		float travel = abs(d-span*progress-.077*ripples);
		float sweep = 1.-smoothstep(.013,.052+aa,travel);
		float wake = 1.-smoothstep(.02,.33,travel);
		float urgent = smoothstep(.7,.98,progress);
		vec3 ink = vec3(.086,.026,.068);
		vec3 warm = mix(vec3(1.,.25,.052),vec3(1.,.71,.23),urgent);
		vec3 layer = mix(vec3(.083,.32,.43),vec3(.72,.20,.072),.37+.5*urgent);
		ALBEDO = mix(layer,ink,trim);
		ALBEDO = mix(ALBEDO,warm,max(lip,crest));
		ALBEDO = mix(ALBEDO,vec3(.99,1.,.79),sweep);
		ALPHA = min(.97,max(.89*trim+.08*lip,.19+.09*urgent+.13*wake+.53*crest+.55*sweep));
	} else {
		// A silver crest breaks on both rims before the water drains.
		float t = clamp(age/.58,0.,1.);
		float distance_to_wave = abs(edge-.08-.71*t-.134*ripples);
		float foam = 1.-smoothstep(.014,.093+aa,distance_to_wave);
		float seam = abs(sin(7.*d-9.*t+1.48*ripples));
		float froth = (1.-smoothstep(.04,.23+aa,seam))*(.47+.29*ripples);
		float pool = 1.-smoothstep(.02,.48,t);
		float light = max(foam,froth);
		ALBEDO = mix(vec3(.014,.27,.43),vec3(.028,.69,.79),clamp(.53+.27*ripples+.22*q,0.,1.));
		ALBEDO = mix(ALBEDO,vec3(.82,1.,.95),light);
		ALPHA = min(.91,.43*pool+.22*(1.-smoothstep(.0,.72,edge))+.7*light)*(1.-smoothstep(.32,1.,t));
	}
}
