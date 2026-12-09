shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform float daylight = 1.0;
uniform vec3 sun_direction = vec3(0.0, 1.0, 0.0);
varying vec3 foam_position;

void vertex() {
	foam_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float travel = fract(UV.y * 1.73 + TIME * 0.43 + sin(UV.x * 6.0) * 0.12);
	float broken = sin(foam_position.x * 2.7 + foam_position.z * 1.91 + TIME * 3.0);
	float ripple = smoothstep(0.69, 0.94, travel) * (1.0 - smoothstep(0.93, 1.0, travel));
	vec2 sides = min(UV, vec2(1.0) - UV);
	float edge = smoothstep(0.0, 0.22, sides.x) * smoothstep(0.0, 0.29, sides.y);
	ALBEDO = mix(vec3(0.21, 0.40, 0.52), vec3(0.65, 0.92, 0.89), daylight);
	ALPHA = edge * ripple * (0.32 + broken * 0.19) * (0.24 + daylight * 0.76);
}
