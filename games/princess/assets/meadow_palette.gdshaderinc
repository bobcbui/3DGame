// Keep the sunlit ground, moving stems and distant turf on one color scale.
float pasture_light(vec2 p) {
	return 0.48 + 0.13 * sin(dot(p,vec2(0.53,0.31)) + 1.6*sin(p.y*0.67))
		+ 0.11 * sin(dot(p,vec2(-0.26,0.34)) + sin(p.x*.62)) + 0.06 * cos(dot(p,vec2(1.25,0.62)));
}

vec3 pasture_paint(float lightness) {
	vec3 paint = mix(vec3(.16,.452,.29),vec3(.62,.77,.31),smoothstep(.06,.98,lightness));
	return OUTPUT_IS_SRGB ? paint : pow(paint,vec3(2.2));
}
