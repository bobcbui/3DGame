shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;

uniform float age;
uniform vec3 hero;
varying float opacity;

void vertex() {
	vec3 p = VERTEX;
	float dt = max(0., age - UV.y * .08);
	if (UV.x < .5) {
		float wave = smoothstep(-.1, .34, age);
		p.xz *= .59 + wave * .41;
		opacity = 1. - smoothstep(.08, .49, age);
	} else if (UV.x < 1.5) {
		float t = clamp(dt / .23, 0., 1.);
		float down = smoothstep(.51 + UV.y * .16, 1.12, dt);
		float h = t * (2. - t) - down;
		p.y = p.y * h - .18 * (1. - h);
		p.xz *= .82 + .18 * h;
		opacity = 1. - down;
	} else if (UV.x < 2.5) {
		float f = smoothstep(.0, .74, dt);
		float angle = -.22 + f * 1.9;
		p.xz = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle))) * p.xz;
		p.xz *= .6 + .48 * smoothstep(0., .52, dt);
		p.y = p.y * smoothstep(0., .25, dt) + f * .35;
		opacity = 1. - smoothstep(.14, .78, dt);
	} else if (UV.x > 3.5) {
		p.y += .034;
		p.xz *= .63 + .37 * smoothstep(.0,.23,age);
		opacity = 1. - smoothstep(.52,1.21,age);
	} else {
		float u = clamp(dt / (.68 + .42 * UV.y), 0., 1.);
		p.y += u * (1. - u) * (3. + UV.y * 3.1);
		p.xz *= .8 + u * 1.22;
		opacity = smoothstep(.0, .09, u) * (1. - smoothstep(.5, .99, u));
	}
	// Keep the character legible through overlapping foreground fragments.
	vec3 eye = (VIEW_MATRIX * vec4(hero,1.)).xyz;
	vec3 v = (MODELVIEW_MATRIX * vec4(p,1.)).xyz;
	vec2 delta = v.xy - eye.xy * (v.z / min(-.1,eye.z));
	float hole = smoothstep(.26,.74,length(delta*vec2(1.,.51)));
	opacity *= mix(.08,1.,max(hole,smoothstep(.0,.46,eye.z-v.z)));
	VERTEX = p;
}

void fragment() {
	ALBEDO = mix(COLOR.rgb, vec3(1.), .21 * (1. - smoothstep(.0, .24, age)));
	ALPHA = opacity * COLOR.a;
}
