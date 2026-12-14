shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;

uniform vec3 lane; // travel, radius, rear cutoff in metres
uniform float progress : hint_range(0., 1.);
uniform vec3 ember : source_color = vec3(1., .28, .12);
uniform vec3 sun : source_color = vec3(1., .92, .63);
varying vec2 ground;

void vertex() {
	ground = VERTEX.xz;
}

void fragment() {
	vec2 p = vec2(abs(ground.x), ground.y);
	float d = min(lane.y - length(p - vec2(0., clamp(p.y, 0., lane.x))), p.y + lane.z);
	float aa = clamp(fwidth(d), .008, .075);
	float late = smoothstep(.7, 1., progress);
	float front = mix(-lane.z, lane.x + lane.y, progress);
	float surge = exp(-abs(p.y - front) * 2.3);
	float passed = smoothstep(-.08, .08, front - p.y);
	float heat = .1 + .33 * passed + .37 * late + .68 * surge;
	vec3 accent = mix(ember, sun, min(heat, 1.));
	// One moving pair of feathered marks, always pointing to the landing.
	float mark = p.y - front + p.x * .67;
	float wing = min(abs(mark), abs(mark + .5));
	float spread = clamp(1. - p.x / 1.22, 0., 1.);
	float plume = (1. - smoothstep(.025, .12, wing)) * spread;
	float rim = 1. - smoothstep(.08 - aa, .08 + aa, d);
	float line = 1. - smoothstep(.14 - aa, .14 + aa, d);
	float halo = 1. - smoothstep(.14, .40, d);
	ALBEDO = mix(ember, sun, .73 * plume);
	ALBEDO = mix(ALBEDO, ember * vec3(.27, .18, .26), line);
	ALBEDO = mix(ALBEDO, accent, rim);
	ALPHA = .085 + .07 * passed + .04 * late + .08 * surge + .74 * plume + .13 * halo;
	ALPHA = mix(ALPHA, .78, line);
	ALPHA = mix(ALPHA, .99, rim) * smoothstep(0., aa, d);
}
