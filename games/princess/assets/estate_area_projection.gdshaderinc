// UV is the offset from this particular impact in metres. UV2 carries
// both radii, including the untouched eye of a ring attack.
uniform vec4 element : source_color;
uniform float progress : hint_range(0.0, 1.0);
uniform bool enraged;
uniform bool outdoors;
uniform vec2 dash_step = vec2(0.0);
uniform vec3 floor_normal = vec3(0.0, 1.0, 0.0);
uniform float target_y;
varying float ground_y;

void vertex() {
	ground_y = VERTEX.y;
	vec4 pos = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	if (outdoors) {
		// Clear short grass along the sightline without moving the boundary
		// on screen. Every vertex in a cast uses the same perspective scale.
		if (PROJECTION_MATRIX[3][3] == 0.0) {
			vec3 sight = CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz;
			float height = abs(dot(sight, floor_normal));
			float limit = min(0.115, 0.68 / max(length(sight), 0.01));
			pos.xyz *= 1.0 - min(limit, 0.20 / max(height, 0.01));
		} else {
			pos.z += 0.20;
		}
	}
	POSITION = PROJECTION_MATRIX * pos;
}
