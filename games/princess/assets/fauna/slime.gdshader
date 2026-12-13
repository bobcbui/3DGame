shader_type spatial;
render_mode cull_back, specular_disabled;

// All three bells use their own Blender vertex gradients. Coordinates stay
// attached to the bell while it squashes, including the fine face details.
uniform int family = 0;
uniform bool crown = false;
const int DEW = 0;
const int TIDE = 1;
const int EMBER = 2;
varying vec3 rest;

void vertex() {
	rest = VERTEX;
}

float mark(float distance_to_edge) {
	float edge = max(.001, fwidth(distance_to_edge) * .7);
	return 1. - smoothstep(-edge,edge,distance_to_edge);
}

float oval(vec2 p, vec2 size) {
	return mark(length(p/size)-1.);
}

void fragment() {
	// glTF COLOR_0 is linear even on compatibility renderers.
	vec3 gel = OUTPUT_IS_SRGB ? sqrt(max(COLOR.rgb,vec3(0.))) : COLOR.rgb;
	gel = mix(gel, vec3(.59,.61,.67),.045);
	float fresh = 1.-clamp(dot(NORMAL,VIEW),0.,1.);
	if (crown) {
		ALBEDO = gel;
		EMISSION = gel * (.112 + .104*fresh);
		ROUGHNESS = .68;
	} else {
		// Flowing inner meniscus, reflected colour under the skirt, and a
		// pale rim. Opaque shading keeps overlapping colonies order-safe.
		float height = family == DEW ? .89 : (family == TIDE ? .84 : .94);
		float y = rest.y / height;
		float x = atan(rest.x, rest.z + .06*y*y);
		float theta = abs(x);
		float hem = y - (.192+.044*cos(6.*x+.45)+.014*cos(13.*x));
		float wave = 1.-smoothstep(.005,.017+fwidth(hem),abs(hem));
		vec3 accent = family == DEW ? vec3(.92,.98,.42) :
			(family == TIDE ? vec3(.48,.95,1.) : vec3(1.,.74,.19));
		vec3 color = gel * (.84 + .13*smoothstep(.04,.7,y));
		color = mix(color,accent,.235*wave+.175*fresh*fresh);
		color += vec3(.14,.175,.19)*smoothstep(.67,.97,fresh);
		// A smaller paired scallop and detached beads catch reflected light.
		float bead = oval(vec2(sin(x*12.),(hem-.049)),vec2(.165,.013));
		color = mix(color,accent,.37*bead);
		float spark = 0.;
		// Two small banks of glints follow the upper surface.
		vec2 spot = vec2(x+.62,y-.732);
		spark += oval(vec2(spot.x,spot.y+.23*spot.x),vec2(.183,.034))*.65;
		spark += oval(vec2(x+.865,y-.733),vec2(.056,.026))*.71;
		spark += oval(vec2(x-.94,y-.65),vec2(.071,.028))*.45;
		spark += oval(vec2(theta-1.31,y-.403),vec2(.039,.025))*.58;
		spark += oval(vec2(theta-1.398,y-.335),vec2(.067,.034))*.48;
		spark += oval(vec2(theta-1.509,y-.404),vec2(.026,.016))*.42;
		// A different forehead seal on each species.
		vec2 rune = vec2(theta*.43,y-.668);
		float stamp;
		if (family == TIDE) {
			stamp = max(0.,oval(rune,vec2(.068,.068))-oval(rune-vec2(0.,.029),vec2(.055,.057)));
		} else if (family == DEW) {
			stamp = oval(vec2(rune.x-rune.y*.58-.036,rune.y),vec2(.022,.055));
		} else {
			stamp = mark(rune.x+.67*abs(rune.y)-.056);
		}
		spark += .72*stamp;
		color = mix(color,accent,.83*stamp);
		// Set the pupils into the curved skin. Slightly narrowed lids and
		// a warmer iris distinguish the fire colony at combat distances.
		vec2 eye = vec2((theta-.324)*.535, y-.49);
		eye.y -= eye.x*(family == EMBER ? .52 : .14);
		vec2 radius = vec2(.055,family == EMBER ? .076 : .091);
		float iris = oval(eye,radius);
		vec3 dark = mix(vec3(.018,.026,.074),vec3(.054,.11,.17),smoothstep(-.02,.08,-eye.y));
		dark += accent*.32*oval(eye+vec2(.0,.045),vec2(.035,.019));
		color = mix(color,dark,iris);
		spark += oval(eye-vec2(-.013,.034),vec2(.015,.016))*.98;
		float cheek = oval(vec2(theta-.545,y-.387),vec2(.094,.018));
		color = mix(color,vec3(1.,.55,.39),.6*cheek);
		float lip = abs(length(vec2(theta*.51,y-.416))-.045);
		color = mix(color,vec3(.033,.043,.093),mark(lip-.006)*mark(y-.406));
		color = mix(color,vec3(1.,1.,.96),min(spark*.88,1.));
		ALBEDO = color;
		EMISSION = color*(.085+.19*fresh*fresh) + spark*.20 + .07*wave*accent;
		ROUGHNESS = .49;
	}
}

void light() {
	float n = dot(NORMAL,LIGHT);
	float band = .11+.37*smoothstep(-.07,.061,n)+.18*smoothstep(.47,.57,n);
	DIFFUSE_LIGHT += LIGHT_COLOR * band * ATTENUATION / PI;
}
