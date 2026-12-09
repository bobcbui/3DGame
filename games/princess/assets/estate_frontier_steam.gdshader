shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform float daylight = 1.0;
uniform vec3 sun_direction = vec3(0.0, 1.0, 0.0);

void fragment() {
	float filaments = sin(UV.x*13.0+UV.y*4.1+sin(UV.y*11.2-TIME*0.86)*0.87);
	float rise = sin(UV.y*14.6+UV.x*7.1+TIME*1.39);
	vec2 edge = min(UV,vec2(1.0)-UV);
	float outline = smoothstep(0.0,0.37,edge.x)*smoothstep(0.0,0.26,edge.y);
	ALBEDO = mix(vec3(0.39,0.55,0.64),vec3(0.79,0.88,0.88),daylight);
	ALPHA = outline * (0.28+filaments*0.085+rise*0.056);
}
