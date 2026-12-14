shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://games/princess/assets/estate_area_projection.gdshaderinc"
uniform float bloom_age = -1.;

void fragment() {
	float r = length(UV);
	float edge = UV2.x-r;
	float aa = clamp(fwidth(r),.009,.09);
	if (edge<0. || (outdoors && abs(ground_y-target_y)>3.6)) { discard; }
	float a = atan(UV.y,UV.x+.00001);
	float u = r/UV2.x;
	float gill = .5+.5*cos(19.*a+u*2.4);
	float scallop = .5+.5*cos(9.*a+u);
	float pleat = smoothstep(.83,.995,gill)*smoothstep(.12,.74,u);
	vec3 honey = vec3(1.,.77,.2);
	vec3 light = vec3(1.,.97,.72);
	vec3 rust = vec3(.83,.081,.055);
	if (bloom_age<0.) {
		// Keep the true hit edge circular. Spots mirror the pattern on the cap.
		float urgent = smoothstep(.62,.97,progress);
		float key = 1.-smoothstep(.071,.109+aa,edge);
		float lip = 1.-smoothstep(.042,.06+aa,edge);
		vec2 spot = vec2((fract(9.*a/TAU+.5)-.5)*r*TAU/9.,edge-.19);
		float mark = 1.-smoothstep(.034,.062+aa,length(spot));
		float gap = abs(u-progress);
		float sweep = 1.-smoothstep(.009,.025+aa*.5,gap);
		float veil = 1.-smoothstep(.02,.21,gap);
		vec3 bed = mix(vec3(.45,.09,.21),rust,urgent);
		bed = mix(bed,honey,.57*pleat+.23*veil);
		ALBEDO = mix(bed,vec3(.15,.027,.012),key);
		ALBEDO = mix(ALBEDO,mix(vec3(1.,.31,.056),honey,urgent),lip);
		ALBEDO = mix(ALBEDO,light,max(sweep,mark));
		ALPHA = min(.97,max(key*.91,.17+.13*urgent+.15*pleat+.11*veil+.58*sweep+.61*mark));
	} else {
		float spread = 1.-pow(1.-min(1.,bloom_age*4.),3.);
		float fold = u-(.82+.14*scallop)*spread;
		float skin = 1.-smoothstep(.006,.026+aa,abs(fold));
		float wave = 1.-smoothstep(.015,.078+aa,abs(u-spread));
		float fade = 1.-smoothstep(.079,.5,bloom_age+.14*(1.-u));
		ALBEDO = mix(mix(rust,honey,scallop*.73+.23*pleat),light,max(skin,wave));
		ALPHA = min(.95,.38*(1.-smoothstep(.0,.09,fold))+.2*pleat+.63*skin+.54*wave)*fade;
	}
}
