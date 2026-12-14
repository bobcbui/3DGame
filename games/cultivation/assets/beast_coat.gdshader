shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Optional sky bounce for backlit animals. Packed coats keep their original response.
uniform bool sky_fill = false;

// U follows each sculpted part from root to tip. Integer bands identify the
// authored coat panel. V wraps the part; its seam sits on the right flank.
float oval_mark(vec2 d) {
	float r = dot(d, d);
	float aa = min(0.6, max(0.035, fwidth(r)));
	return 1.0 - smoothstep(1.0-aa, 1.0+aa, r);
}

void fragment() {
	float panel = floor(UV.x * 0.5 + 0.001);
	float t = clamp(UV.x - 2.0*panel, 0.0, 1.0);
	float angle = (1.0 - UV.y)*TAU;
	float flank = sin(angle);
	vec3 coat = COLOR.rgb;
	float tuft = t*67.0 + 1.1*sin(angle*7.0+t*7.0) + .33*sin(angle*19.0-t*16.0);
	float grain = (.55*cos(tuft*TAU)+.45*sin(tuft*11.5+angle*8.0))*(1.0-smoothstep(.15,.52,fwidth(tuft)));
	coat *= 1.0+.038*grain;
	if (panel == 1.0) {
		// Two offset rows, irregular size and taper at the shoulder.
		float row = 0.0;
		for (int i=0; i<2; i++) {
			float k = t*10.8 + float(i)*.48;
			float number = floor(k+.5);
			float height = .18 + float(i)*.28+.072*sin(number*1.78+.9*float(i));
			vec2 d = vec2((fract(k+.5)-.5)/(.15+.035*cos(number*2.3)),(flank-height)/(.071+.013*sin(number)));
			row = max(row,oval_mark(d));
		}
		row *= smoothstep(.055,.12,t)*(1.0-smoothstep(.62,.75,t));
		coat = mix(coat,vec3(.88,.73,.47),row*.92);
	} else if (panel == 2.0) {
		float saddle = smoothstep(.48,.65,flank-.20*cos(t*8.0)-.038*sin(t*112.0));
		coat = mix(coat,coat*vec3(.65,.77,.88),saddle*.48);
	} else if (panel == 3.0 || panel == 4.0) {
		float mask = smoothstep(.23,.34,flank + .24*cos(t*6.3)) * (1.0-smoothstep(.45,.70,flank));
		float face = smoothstep(.26,.42,t)*(1.0-smoothstep(.75,.89,t));
		coat = mix(coat,coat*vec3(.58,.62,.67),mask*face*.68);
	} else if (panel == 6.0) {
		float barb = t*30.0 + abs(cos(angle))*4.0;
		coat *= .94+.07*smoothstep(.2,.7,cos(barb*TAU))*(1.0-smoothstep(.15,.5,fwidth(barb)));
		coat = mix(coat,coat*1.38, .73*smoothstep(.92,.995,flank));
	} else if (panel == 7.0 || panel == 8.0) {
		// Stagger each transverse row, leaving a bright rim on one scale edge.
		vec2 cell = vec2(t*(panel==7.0 ? 7.0 : 12.0),UV.y*18.0);
		cell.y += .5*mod(floor(cell.x),2.0);
		vec2 d = fract(cell)-.5;
		float arch = d.x + 1.30*d.y*d.y;
		float fade = 1.0-smoothstep(.2,.65,max(fwidth(cell.x),fwidth(UV.y*18.0)));
		float ridge = (1.0-smoothstep(.008,.065,abs(arch-.34))) * fade;
		float shine = (1.0-smoothstep(.02,.14,abs(arch-.25))) * fade;
		coat = coat*(1.0-.25*ridge) + vec3(.045,.096,.070)*shine;
	}
	if (sky_fill) {
		float edge = 1.-clamp(dot(NORMAL,VIEW),0.,1.);
		float up = (INV_VIEW_MATRIX * vec4(NORMAL,0.)).y;
		float light = smoothstep(-.27,.46,up);
		float rim = smoothstep(.39,.86,edge)*(.2+.8*light);
		// Warm undercoat and a cool edge along the brow, ears and back.
		vec3 wash = sqrt(max(coat,vec3(0.)));
		EMISSION = wash*(.095+.17*light)*vec3(1.,.93,1.) + vec3(.135,.21,.29)*rim;
		coat *= 1.-.18*light;
	}
	ALBEDO = coat;
	// Fur scatters across its silhouette, feathers carry a satin band and
	// the scale lips catch a tighter reflection than the recessed scales.
	float feather = float(panel == 6.0);
	float scale_gloss = .5 + .5*cos(angle*18.0 + TAU*t*7.0);
	float scale_filter = 1.0-smoothstep(.18,.55,fwidth(UV.y*18.0));
	ROUGHNESS = panel>=7.0 ? .52-.105*mix(.5,scale_gloss,scale_filter) : .82-.15*feather-.037*grain;
	RIM = panel>=7.0 ? .08 : .18-.06*feather;
	RIM_TINT = .66;
	SPECULAR = panel>=7.0 ? .35 : .21;
}

