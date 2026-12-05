shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

#include "res://assets/cloth_relief.gdshaderinc"

uniform vec4 dye : source_color = vec4(1.0);
uniform vec4 thread : source_color = vec4(0.9, 0.76, 0.49, 1.0);
uniform float hem_y;
uniform float pattern = 0.0;
uniform bool painted_panels = false;
varying vec3 panel_color;

void vertex() {
	panel_color = COLOR.rgb;
	if (painted_panels && !OUTPUT_IS_SRGB) {
		panel_color = mix(panel_color / 12.92, pow((panel_color + 0.055)/1.055, vec3(2.4)), step(vec3(0.04045), panel_color));
	}
}

float thread_line(float distance, float width) {
	float aa = max(fwidth(distance), 0.0003);
	return 1.0 - smoothstep(width, width + aa, abs(distance));
}

void fragment() {
	// UV2 is the panel's bind-space position in metres. Borders follow the
	// cloth while skinning, changing body shape or adding an inner garment.
	vec2 p = UV2;
	float h = p.y - hem_y;
	float winding = sin(p.x * 64.0 + 0.7*sin(p.y*13.0) + pattern);
	vec2 tile = p * vec2(14.0, 15.0);
	tile.x += 0.5 * mod(floor(tile.y), 2.0);
	vec2 local = fract(tile) - 0.5;
	float petal = abs(local.x) + abs(local.y) + 0.07*cos(atan(local.y,local.x + 0.00001)*4.0 + pattern);
	float damask = thread_line(petal - 0.32, 0.016) * (1.0 - smoothstep(0.10,0.45,length(fwidth(tile))));
	float border = thread_line(h - 0.013, 0.0012) + thread_line(h - 0.034 - 0.006*winding, 0.0015);
	float stitch = clamp(border + 0.48*damask*(1.0-smoothstep(0.055,0.088,h)), 0.0, 1.0);
	// Crossed warp and weft follow the bind-space panel through every pose.
	// Fade the relief once a pixel covers half a repeat to prevent distant shimmer.
	vec2 loom = p * vec2(168.0, 128.0);
	vec2 coverage = vec2(1.0) - smoothstep(vec2(0.14), vec2(0.49), fwidth(loom));
	vec2 yarn = cos(TAU * loom + vec2(0.3*sin(loom.y*TAU),0.0)) * coverage;
	float weave = .56*yarn.x + .44*yarn.y;
	float selvedge = thread_line(h-.005, .0014) * (1.0-smoothstep(.04,.12,fwidth(h)*128.0));
	vec3 pigment = dye.rgb * (painted_panels ? panel_color : vec3(1.0));
	vec3 cloth = pigment * (0.986 + 0.085*damask + 0.035*winding + .052*weave - .11*selvedge);
	ALBEDO = mix(cloth, mix(thread.rgb, pigment, 0.35), stitch*0.78);
	float relief = .00015*weave + .00082*stitch - .00032*selvedge;
	NORMAL = fabric_normal(VERTEX, NORMAL, relief * length(MODEL_MATRIX[1].xyz));
	ROUGHNESS = mix(.82 - .09*damask - .04*weave, .47, stitch);
	RIM = .12 + .07*damask;
	RIM_TINT = .68;
	SPECULAR = 0.27 + stitch*0.12;
}

