shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;

// One moving, faceted light, its two ribbons, a landing ripple and sparks
// share the same instance. Their local origin is on the terrain.
uniform float age = 0.;
uniform vec4 accent : source_color;
uniform vec4 edge : source_color;
uniform bool arrows;
uniform float release_at;
uniform vec3 hero;
varying float strength;
varying float flare;

void vertex() {
	float dt = age - INSTANCE_CUSTOM.x;
	float phase = INSTANCE_CUSTOM.y * 6.283185;
	float scale = mix(.80, 1.15, INSTANCE_CUSTOM.z);
	vec2 side = vec2(cos(phase), sin(phase));
	vec3 p = VERTEX;
	bool glint = UV.x > 2.5;
	flare = 0.;
	if (UV.x < .5 || glint) {
		// The first crystals form when the staff reaches its highest point.
		// Later waves and the bow retain their full travel time.
		float fall = clamp(INSTANCE_CUSTOM.x-release_at,.01,.46);
		float u = clamp(1. + dt/fall, 0., 1.);
		float lift = 1. - u*(.52 + .48*u);
		float height = mix(5.7, 7.2, INSTANCE_CUSTOM.w);
		float trail = max(0., p.y);
		p.y *= (1. - smoothstep(.0,.13,dt)) * scale;
		p.xz = p.xz*scale + side * ((arrows ? .14 : .08) * (height*lift + trail));
		p.y += lift*height;
		strength = smoothstep(.0,.18,u)*(1.-smoothstep(-.01,.13,dt));
		flare = smoothstep(-.068,-.007,dt)*(1.-smoothstep(.012,.13,dt));
	} else {
		float t = clamp(dt/.55,0.,1.);
		strength = smoothstep(-.018,.036,dt)*(1. - smoothstep(.13,.55,dt));
		if (UV.x < 1.5) {
			p.xz *= scale*(.26+.74*t*(2.-t));
			p.y += t*.08;
		} else {
			p.xz *= scale*(.16+.84*t);
			p.y += t*(1.-t)*(1.9 + 1.3*INSTANCE_CUSTOM.w);
		}
	}

	// Only the contact ring inherits the slope. Keep the falling trail and
	// sparks in world space so they still converge at the original instant.
	if (UV.x < .5 || UV.x >= 1.5) {
		p.y -= dot(p.xz, vec2(MODEL_MATRIX[0].y,MODEL_MATRIX[2].y));
	}
	// Keep the silhouette readable when the player stands in the effect.
	vec3 eye = (VIEW_MATRIX * vec4(hero,1.)).xyz;
	vec3 v = (MODELVIEW_MATRIX * vec4(p,1.)).xyz;
	vec2 delta = v.xy - eye.xy * (v.z / min(-.1, eye.z));
	float clear = smoothstep(.26,.65,length(delta*vec2(1.,.46)));
	strength *= mix(.10,1.,max(clear,smoothstep(.0,.64,eye.z-v.z)));
	if (glint) {
		float theta = .13*sin(phase+age*9.);
		vec2 corner = mat2(vec2(cos(theta),sin(theta)),vec2(-sin(theta),cos(theta)))*UV2;
		v.xy += corner*scale*vec2(.30,.44)*(.89+.78*flare);
	}
	POSITION = PROJECTION_MATRIX*vec4(v,1.);
}

void fragment() {
	vec3 tint = mix(edge.rgb,accent.rgb,smoothstep(.0,.52,UV.y));
	if (UV.x>2.5) {
		vec2 p = abs(UV2);
		float r = length(p);
		float blade = 1.-smoothstep(.63,.99,p.x+p.y+8.*p.x*p.y);
		float glow = 1.-smoothstep(.12,1.,r);
		ALBEDO = mix(accent.rgb,vec3(1.,.91,.56),blade);
		ALBEDO = mix(ALBEDO,vec3(1.,1.,.94),1.-smoothstep(.076,.38,r));
		ALPHA = strength*max(.95*blade,(.32+.32*flare)*glow);
	} else {
		ALBEDO = mix(tint,vec3(1.,.99,.90),smoothstep(.55,1.,UV.y));
		ALPHA = UV2.x*strength;
	}
}
