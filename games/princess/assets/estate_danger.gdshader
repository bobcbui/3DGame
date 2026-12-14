shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;

// Match the attacker's 3-D distance check before the small display lift.
// The clock travels on this same boundary, even across a ridge or a hollow.
uniform float radius = 3.05;
uniform vec2 facing = vec2(0., 1.);
uniform float progress : hint_range(0.0,1.0) = 0.;
uniform vec4 edge : source_color = vec4(1., .28, .15, 1.);
uniform vec4 flash : source_color = vec4(1., .90, .60, 1.);
uniform vec2 slope = vec2(0.);
uniform float lift = 0.;
uniform vec3 floor_normal = vec3(0., 1., 0.);
uniform float clearance = 0.;
uniform float quake = -1.;
uniform float frost_burst = -1.;
uniform vec4 knuckles;
varying vec3 ground;

void vertex() {
	VERTEX.y += dot(slope, VERTEX.xz);
	ground = VERTEX;
	VERTEX.y -= lift;
	vec4 pos = MODELVIEW_MATRIX * vec4(VERTEX, 1.);
	// Project the real ground, then pull it towards the eye along the sightline
	// to clear short grass. A single scale for the patch preserves interpolation
	// and clip-space XY/W, so the edge stays at the player's feet on a slope.
	if (PROJECTION_MATRIX[3][3] == 0.) {
		vec3 sight = CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz + vec3(0., lift, 0.);
		float height = abs(dot(sight, floor_normal));
		// Bound the pull when the camera is very close or grazing the ridge.
		float limit = min(.115, .68 / max(length(sight), .01));
		pos.xyz *= 1. - min(limit, clearance / max(height, .01));
	} else {
		pos.z += clearance;
	}
	POSITION = PROJECTION_MATRIX * pos;
}

// Two short sets of irregular fissures spread out from the knuckles.
float fissure(vec2 p) {
	float d = length(p);
	float a = atan(p.y,p.x+.00001);
	float bend = abs(fract(d*5.6+.15)*2.-1.);
	float cut = abs(sin(4.*a + .77*bend + 1.1*sin(3.*a)));
	float line = 1.-smoothstep(.004,.022,cut*d);
	return line * (1.-smoothstep(.21,.57,d)) * smoothstep(d-.15,d+.04,quake*6.);
}

void fragment() {
	float r = length(ground) / radius;
	float pixel = fwidth(r);
	float aa = clamp(pixel, .002, .026);
	if (r >= 1.) { discard; }
	float end = smoothstep(.72, 1., progress);

	// Keep the interior transparent enough to see other strikes. With three
	// overlapping disks their combined opacity still stays below 19%.
	ALBEDO = edge.rgb;
	ALPHA = .038 + .027 * end;
	if (frost_burst >= 0.) {
		if (r < .80) { discard; }
		float phase = frost_burst / .22;
		float a = atan(ground.z, ground.x + .00001);
		float cuts = abs(fract(a * (24. / TAU) - .52*phase) * 2. - 1.);
		float tip = smoothstep(.80 + .16*cuts, .99, r);
		float crest = smoothstep(.96 - aa, .96 + aa, r);
		ALBEDO = mix(vec3(.025,.43,.84), vec3(.79,1.,1.), crest);
		ALPHA = (.47*tip + .50*crest) * (1. - smoothstep(.06,.96,phase+.2*cuts));
		ALPHA *= 1. - smoothstep(1. - aa,1.,r);
	} else if (quake >= 0.) {
		vec2 p = ground.xz / radius;
		vec2 a = p-knuckles.xy;
		vec2 b = p-knuckles.zw;
		float cracks = max(fissure(a),fissure(-b));
		float d = min(length(a),length(b));
		float hit = (1.-smoothstep(.025,.30,d))*(1.-smoothstep(.02,.19,quake));
		float travel = 1.-pow(1.-min(1.,quake*3.6),2.);
		float ring = abs(r-mix(.29,.99,travel));
		float crest = (1.-smoothstep(.005,.028+aa,ring))*(1.-smoothstep(.15,.32,quake));
		float dust = (1.-smoothstep(.0,.155,ring))*(1.-smoothstep(.03,.36,quake));
		float heat = max(hit,crest*.79)+cracks*(1.-smoothstep(.04,.47,quake));
		ALBEDO = mix(mix(vec3(.10,.055,.042),edge.rgb,1.-smoothstep(.15,.49,quake)),flash.rgb,min(1.,heat));
		ALPHA = min(.94,hit+crest*.9+dust*.35+cracks*.90)*(1.-smoothstep(.27,.91,quake));
	} else if (r > .86) {
		// Two warm tips close on the attacker's forward direction.
		float side = dot(ground.xz, vec2(facing.y, -facing.x));
		float arc = atan(abs(side), dot(ground.xz, facing) + .00001) / PI;
		float gap = arc - (1. - progress);
		float swept = smoothstep(-.021, .021, gap);
		float tip = 1. - smoothstep(.014, .068, abs(gap));
		float heat = .06 + .38 * swept + .35 * end + .77 * tip;
		vec3 color = mix(edge.rgb, flash.rgb, min(heat, 1.));

		// A dark inner keyline separates the bright edge from sunlit grass.
		// Keep all coverage inside the hit radius even on a foreshortened rim.
		float halo = smoothstep(.88, .98, r);
		float pad = smoothstep(.015, .042, pixel) * .038;
		float line = .948 - pad - .44 * aa - .009 * tip;
		float bright = .969 - pad - .36 * aa - .009 * tip;
		float keyline = smoothstep(line - aa, line + aa, r);
		float rim = smoothstep(bright - aa, bright + aa, r);
		ALBEDO = mix(edge.rgb, edge.rgb * vec3(.39, .27, .40), keyline);
		ALBEDO = mix(ALBEDO, color, rim);
		ALPHA += halo * (.10 + .10 * tip);
		ALPHA = mix(ALPHA, .70, keyline);
		ALPHA = mix(ALPHA, .96, rim) * (1. - smoothstep(1. - aa, 1., r));
	}
}
