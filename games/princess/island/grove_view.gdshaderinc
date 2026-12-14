// Only private copies of near estate trees opt into the camera corridor.
// Leaves and bark share a pixel threshold, so overlapping branches cannot
// fill the opening back in. No transparent sort or changes to collision.
// X is the signed shoulder offset divided by depth. Y is the distance
// along the view axis, zero for first person and for other game modes.
uniform vec2 subject_view = vec2(0.);
bool grove_hides(vec3 p, vec2 pixel) {
	float behind = -p.z - subject_view.y;
	if (subject_view.y <= 0. || behind >= 2.05) return false;
	// Clear both the character and the centre line. Start the depth fade
	// past the feet so a trunk next to the player cannot stipple the pose.
	vec2 ray = p.xy / max(.25,-p.z);
	ray.x -= clamp(ray.x,min(0.,subject_view.x),max(0.,subject_view.x));
	float lateral = length(vec2(ray.x, ray.y * .77));
	float veil = max(smoothstep(.38,.74,lateral),smoothstep(1.05,2.05,behind));
	float pattern = fract(52.982 * fract(dot(pixel,vec2(.06711,.005837))));
	return veil <= pattern;
}
