// Broad gusts travel across the grass and reach the crown above it.
float meadow_gust(vec2 position, float time) {
	return 0.52 * sin(dot(position, vec2(0.42, 0.26)) - time * 1.70)
	     + 0.30 * sin(dot(position, vec2(0.17, -0.25)) - time * 1.14)
	     + 0.18 * sin(dot(position, vec2(1.8, 1.12)) - time * 2.6);
}
