shader_type canvas_item;
render_mode unshaded;

uniform vec2 extent = vec2(1.0);
uniform float radius = 0.0;
uniform bool shade_bottom = false;
uniform bool library = false;
uniform float paper_balance = 0.0;

varying vec2 local_position;

void vertex() {
	local_position = VERTEX;
}

void fragment() {
	vec2 half_extent = extent * 0.5;
	vec2 distance_to_edge = abs(local_position - half_extent) - half_extent + vec2(radius);
	float outside = length(max(distance_to_edge, vec2(0.0))) - radius;
	if (radius > 0.0) {
		COLOR.a *= 1.0 - smoothstep(-0.65, 0.6, outside);
	}
	if (paper_balance > 0.0) {
		float bottom = smoothstep(0.84, 1.0, local_position.y / max(extent.y, 1.0));
		COLOR.rgb = mix(COLOR.rgb, vec3(0.968, 0.941, 0.900), paper_balance * (1.0 - bottom * 0.66));
	}
	if (shade_bottom) {
		vec2 p = local_position / max(extent, vec2(1.0));
		float shade = smoothstep(0.35, 0.99, p.y) * (0.40 + 0.39 * (1.0 - smoothstep(0.34, 0.89, p.x)));
		if (library) {
			shade = smoothstep(0.29, 1.02, p.y) * 0.89 + smoothstep(.09,.83,p.y) * .19 * (1.0-p.x);
			COLOR.rgb = mix(COLOR.rgb, vec3(.026,.053,.138), min(.98,shade));
		} else {
			COLOR.rgb = mix(COLOR.rgb, vec3(0.064, 0.157, 0.123), shade);
		}
	}
}
