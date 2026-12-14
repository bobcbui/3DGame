shader_type spatial;
render_mode unshaded, cull_back, blend_mix, depth_draw_never, shadows_disabled;
uniform float charge = 0.;
uniform float fracture = 0.;
varying vec3 local;

void vertex() {
	local = VERTEX;
	VERTEX *= 1. + .18 * fracture;
}

void fragment() {
	float rim = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),2.);
	// The turquoise facets carry the same lozenge cut as the two inlays.
	float u = atan(local.x,local.z+.00001) * (12./TAU) + TIME*.11;
	float v = local.y * 1.32;
	vec2 tile = vec2(u+v,u-v);
	vec2 bevel = abs(fract(tile)-.5);
	float edge = max(bevel.x,bevel.y);
	float seam = smoothstep(.475,.5,edge);
	float inset = 1.-smoothstep(.015,.044,abs(edge-.26));
	float crystal = (1.-smoothstep(.0,.12,edge))+.74*inset;
	float band = 1.-smoothstep(.17,.48,abs(v));
	float gleam = .5+.5*sin(4.*v-2.2*TIME);
	float sigil = crystal*band;
	float panel = fract(dot(floor(tile),vec2(.291,.611))+.217);
	float broken = 1.-smoothstep(panel*.78+.01,panel*.78+.22,fracture);
	float flash = smoothstep(.0,.12,fracture);
	vec3 jade = mix(vec3(.018,.25,.31),vec3(.19,.89,.80),rim+.39*gleam);
	vec3 gold = mix(vec3(.64,1.,.90),vec3(1.,.78,.29),charge);
	ALBEDO = mix(jade,gold,min(1.,sigil+seam*.41+flash));
	ALPHA = min(.89,.055+rim*.56+panel*.036+seam*(.06+rim*.39+flash*.68)+sigil*.47+flash*.21)*broken;
}
