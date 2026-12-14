shader_type spatial;
render_mode cull_back, specular_disabled;

// Only the crystal wolf instances receive this material. Local coordinates
// stay attached to each rigid part while the neck and paws are animated.
uniform bool eyes = false;
varying vec3 point;

void vertex() {
	point = VERTEX;
}

void fragment() {
	vec3 pigment = COLOR.rgb;
	if (eyes) {
		float amber = smoothstep(.12,.51,pigment.r);
		ALBEDO = pigment*(1.-.39*amber);
		EMISSION = pigment*(.075+.54*amber);
	} else {
		float lightness = dot(pigment,vec3(.22,.64,.14));
		vec3 slate = vec3(.047,.071,.133);
		vec3 ash = vec3(.26,.345,.46);
		vec3 snow = vec3(.605,.637,.685);
		vec3 coat = mix(slate,ash,smoothstep(.04,.38,lightness));
		coat = mix(coat,snow,smoothstep(.35,.79,lightness));
		// Preserve the mouth, nose, ear lining and lower guard hairs.
		float warmth = smoothstep(.045,.24,pigment.r-pigment.g);
		coat = mix(coat,pigment,.24+.47*warmth);
		coat *= .38+.62*smoothstep(.014,.153,lightness);
		float turn = 1.-clamp(dot(NORMAL,VIEW),0.,1.);
		float strand = UV.y*TAU*6.+sin(UV.x*10.+UV.y*TAU*3.);
		float detail = 1.-smoothstep(.32,1.5,fwidth(strand));
		coat *= 1.+detail*.052*smoothstep(.09,.84,cos(strand));
		// The leg pivots sit above the ground. All other parts are above this band.
		float sock = 1.-smoothstep(-.666,-.51,point.y+.56*abs(point.x));
		coat = mix(coat,mix(slate,ash,.12+.67*smoothstep(-.758,-.681,point.y)),sock*.81);
		coat *= 1.-.115*smoothstep(.48,.70,lightness);
		ALBEDO = coat;
		EMISSION = coat*(.052+.13*turn*turn*turn);
	}
	ROUGHNESS = .86;
}

void light() {
	float nl = dot(NORMAL,LIGHT);
	vec3 diffuse = mix(vec3(.19,.24,.36),vec3(.57,.67,.79),smoothstep(-.19,.07,nl));
	diffuse = mix(diffuse,vec3(.82,.91,.98),smoothstep(.28,.51,nl));
	DIFFUSE_LIGHT += diffuse * LIGHT_COLOR * ATTENUATION / PI;
}
