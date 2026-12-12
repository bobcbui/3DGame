shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://assets/garment_fit.gdshaderinc"
#include "res://assets/cloth_relief.gdshaderinc"

uniform vec4 dye : source_color;
uniform vec4 trim : source_color;
uniform float hip;
uniform float neck;
uniform float foot;
uniform bool outdoor_fabric = false;
uniform bool illustrated = false;
varying vec3 pattern;
varying flat int piece;

void vertex() {
	pattern = vec3(UV,UV2.x);
	piece = int(round(UV2.y));
	VERTEX += NORMAL * cloth_ease(pattern,0,vec3(hip,neck,foot));
}

float seam(float d, float width) {
	float aa = max(.00027,.55*fwidth(d));
	return 1.0-smoothstep(width-aa,width+aa,abs(d));
}
float yarn(float cycles) {
	return cos(TAU*cycles)*(1.0-smoothstep(.16,.50,fwidth(cycles)));
}

float fold_profile(float distance_in_widths) {
    return exp(-distance_in_widths*distance_in_widths);
}

void fragment() {
	float x = abs(pattern.x);
	float y = pattern.y;
	float front = 1.0-smoothstep(-.058,-.025,pattern.z);
	vec3 green = dye.rgb;
	vec3 cream = trim.rgb;
	vec3 rib = green*vec3(.45,.60,.53);
	vec3 brass = vec3(.76,.46,.15);
	vec3 base = green;
	float rough = outdoor_fabric ? .87 : .78;
	float metal = 0.0;
	float relief = 0.0;
	if (piece == 3) {
		base = brass;
		metal = .82;
		rough = .31;
	} else {
		if (piece == 0) {
			float border = y-(1.150+.043*pow(clamp(x/.16,0.0,1.0),2.0));
			base = mix(cream,green,smoothstep(-.0013,.0013,border));
			base = mix(base,cream,seam(border-.005,.00095)*.90);
			float stitch = (.5+.5*yarn((pattern.x+.34*pattern.z)*215.0));
			base *= 1.0-.15*stitch*seam(border+.0024,.00085);
			float pocket = y-(.974+.76*(x-.083));
			float ends = smoothstep(.057,.062,x)*(1.0-smoothstep(.122,.128,x))*front;
			base = mix(base,rib,seam(pocket,.0063)*ends);
			base = mix(base,green,seam(pocket-.0005,.0041)*ends);
			base *= 1.0+.12*stitch*seam(pocket-.0047,.0010)*ends;
			// Raglan topstitching and an embroidered two-stroke summit mark.
			float shoulder = x - (.063+(1.325-y)*.65);
			base *= 1.0-.17*seam(shoulder,.0012)*smoothstep(1.217,1.249,y)*front;
			vec2 badge = vec2(pattern.x-.078,y-1.238);
			float mark = seam(badge.y+.90*abs(badge.x)-.007,.0022)*(1.0-smoothstep(.010,.013,abs(badge.x)));
			base = mix(base,cream,mark*front);
			// Bias towards the side seam; the zipper holds the middle panel flat.
			float pocket_pull = fold_profile((x-.107)*21.0)*smoothstep(.015,.073,x);
			float crease = (y-.970-.27*(x-.089)-.007*sin(23.0*x));
			float gather = (y-1.009+.30*(x-.087));
			float tuck = fold_profile(crease*94.0)-.60*fold_profile((crease+.012)*83.0);
			float drape = fold_profile(gather*73.0)-.50*fold_profile((gather+.016)*66.0);
			relief = (.0035*tuck+.0023*drape)*pocket_pull*front;
			relief += .0008*seam(border,.0016) + .0012*ends*seam(pocket-.004,.002);
			rough = mix(.86,.74,smoothstep(-.003,.003,border)) + .04*float(outdoor_fabric);
			base *= 1.0+.018*tuck*pocket_pull*front;
		} else if (piece == 1) {
			base = mix(base,cream,seam(x-.347,.0032)*.93);
			float angle = atan(y-1.289,pattern.z+.004);
			float fold = 81.0*x+2.0*sin(angle)+.8*sin(2.0*angle+37.0*x);
			float elbow = smoothstep(.29,.37,x)*(1.0-smoothstep(.458,.482,x));
			relief = .0031*elbow*sin(fold)+.0010*elbow*sin(fold*1.9);
			base *= 1.0+.046*elbow*sin(fold);
		} else {
			bool sleeve = piece == 2 && x>.32;
			float angle = atan(pattern.x/.052,-pattern.z/.060);
			float facing_front = max(cos(angle),0.0);
			float collar_y = 1.350-.024*facing_front-.010*pow(facing_front,12.0);
			float band = piece == 4 ? y-collar_y-.019 : (sleeve ? x-.496 : y-.902-.013*pow(clamp(x/.165,0.0,1.0),4.0));
			base = mix(rib,cream,seam(band,.0037));
			float ribbing = piece == 4 ? angle*19.0 : (sleeve ? atan(y-1.290,pattern.z+.010)*16.0 : atan(pattern.x,-pattern.z)*48.0);
			float knit = yarn(ribbing);
			base *= 1.0+.067*knit;
			relief = .00070*knit;
			rough = .92;
		}
		float thread = (y+.54*pattern.x+.18*pattern.z)*360.0;
		float twill = .72*yarn(thread)+.28*yarn(thread*.81-400.0*pattern.x);
		base *= 1.0+.029*twill;
		relief += .00017*twill;
		if (piece != 1) {
			float tape = seam(pattern.x,.0034)*front;
			float teeth = seam(pattern.x,.00175)*front;
			base = mix(base,rib*.39,tape);
			float tooth = yarn(y*340.0+.24*sign(pattern.x));
			base = mix(base,brass*(.87+.22*tooth),teeth);
			relief += .0009*teeth*tooth;
			metal = teeth*.52;
		}
	}
	// Bind-space folds keep their direction as the skinned sleeves bend.
	NORMAL = fabric_normal(VERTEX, NORMAL, relief * length(MODEL_MATRIX[1].xyz));
	if (illustrated) {
		float rim = 1.0 - smoothstep(0.0, 0.57, abs(dot(NORMAL, VIEW)));
		base *= 1.0 - rim * 0.18;
		EMISSION = base * (0.072 + 0.22 * metal);
	}
	ALBEDO = base;
	METALLIC = metal;
	ROUGHNESS = mix(rough,.35,metal);
	SPECULAR = mix(.33,.65,metal);
}
