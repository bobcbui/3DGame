shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;

uniform float alert : hint_range(0.0, 1.0) = 0.0;
uniform float phase_offset = 0.0;
uniform vec4 dusk : source_color = vec4(0.40, 0.32, 0.61, 1.0);
uniform vec4 ember : source_color = vec4(0.96, 0.27, 0.34, 1.0);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x + 0.00001);
	float t = TIME * 0.82 + phase_offset;
	float eddy = sin(3.0*a - t + 5.0*r) * 0.024 + sin(5.0*a + t*0.65 + 7.0*r) * 0.012;
	float radius = r + eddy * smoothstep(0.1, 0.75, r);
	float spiral = a*3.0 + 11.0*r + 0.6*sin(a*2.0 - 6.0*r + t*0.4) - t*1.9;
	float fold = 0.5 + 0.5*cos(spiral);
	float wisps = pow(fold, 6.0) * (0.60 + 0.4*sin(spiral*2.0 + r*17.0));
	float filament = pow(0.5 + 0.5*cos(spiral*2.0 + r*14.0 + sin(a*3.0 - t)), 14.0);
	float well = smoothstep(0.20, 0.49, radius);
	float rim = exp(-48.0 * abs(radius - (0.82 + 0.045*sin(spiral))));
	float edge = 0.86 + 0.09*fold;
	float mist = 1.0 - smoothstep(edge-0.07, edge+0.025, radius);
	float pulse = 0.88 + 0.12*sin(t*3.4);
	vec3 glow = mix(dusk.rgb, ember.rgb, alert);
	vec3 ink = mix(vec3(0.007,0.005,0.016), vec3(0.035,0.024,0.06), well);
	ALBEDO = ink + glow * well * (0.055 + 0.39*wisps + 0.12*filament + rim*(0.66+alert*0.22)) * mix(1.0,pulse,alert);
	ALPHA = mist;
}
