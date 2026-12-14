uniform sampler2D atlas_ground : filter_linear, repeat_disable;
uniform sampler2D atlas_hydrology : filter_linear, repeat_disable;
uniform sampler2D water_pattern : filter_linear_mipmap, repeat_enable;
uniform vec2 atlas_origin;
uniform float atlas_spacing = 3.75;

float atlas_ripple_seed(vec2 cell) {
	vec3 seed = fract(cell.xyx*vec3(.1031,.1030,.0973));
	seed += dot(seed,seed.yzx+33.33);
	return fract((seed.x+seed.y)*seed.z);
}

float atlas_ripple_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 fraction = fract(p);
	fraction = fraction * fraction * (3.0 - 2.0 * fraction);
	// Hash the lattice coordinates themselves so neighbouring cells agree at a shared corner.
	vec4 random = vec4(atlas_ripple_seed(cell),atlas_ripple_seed(cell+vec2(1.0,0.0)),
		atlas_ripple_seed(cell+vec2(0.0,1.0)),atlas_ripple_seed(cell+vec2(1.0)));
	return mix(mix(random.x,random.y,fraction.x),mix(random.z,random.w,fraction.x),fraction.y);
}

float atlas_water_depth(vec3 world_at) {
	vec2 atlas_uv = ((world_at.xz - atlas_origin) / atlas_spacing + 0.5) / vec2(textureSize(atlas_ground, 0));
	vec2 elevation = texture(atlas_ground, atlas_uv).rg;
	return max(world_at.y - (dot(elevation, vec2(256.0, 1.0)) * (255.0 * 0.025) - 128.0), 0.0);
}

// Successive scales of the same world-space breeze. Independent drifts
// keep the short facets moving across the swell without following the eye.
vec4 estate_wind(vec2 p, float seconds, float flow) {
	vec2 w = vec2(.916*p.x + .401*p.y, .916*p.y - .401*p.x);
	float swell = texture(water_pattern, w*.011 + vec2(.0018,-.0027)*seconds).r;
	vec2 turn = vec2(swell, 1.-swell);
	float crest = texture(water_pattern, w*vec2(.041,.148) + turn*.072
		+ vec2(.006,-.027-.030*flow)*seconds).r;
	float curl = texture(water_pattern, w.yx*vec2(.308,.091) + vec2(crest,swell)*.056
		+ vec2(-.042-.047*flow,-.007)*seconds).r;
	vec2 lens = texture(water_pattern, p*.067 + turn*.071 + vec2(crest,curl)*.013
		+ vec2(-.002,.003)*seconds).rg;
	float caustic = (1.-smoothstep(.014,.126,lens.g))*smoothstep(.13,.74,lens.r);
	return vec4(swell,crest,curl,caustic);
}

// The thin line at the beach stays pinned; the next crest runs in, splits
// and recedes. Use filtered world-space waves to break up the contour.
float estate_shore(float depth, vec4 wind, float seconds) {
	float surge = .085 + .082*wind.x + .055*sin(4.5*wind.x + seconds*1.17) + .074*(wind.y-.5);
	float lace = 1.-smoothstep(.012,.078,abs(depth-surge));
	float speck = smoothstep(.24,.71,.68*wind.y + .32*wind.z);
	float edge = 1.-smoothstep(.012,.082,depth);
	return max(edge*(.42+.33*wind.z),lace*(.13+.72*speck));
}

vec3 atlas_water_color(vec3 world_at, vec3 eye_position, float fallback_kind,
		float sun_amount, vec3 sun_ray, vec3 moon_ray, float seconds) {
	vec2 p = world_at.xz;
	vec2 atlas_uv = ((p - atlas_origin) / atlas_spacing + 0.5) / vec2(textureSize(atlas_ground, 0));
	float depth = atlas_water_depth(world_at);
	float channel_type = texture(atlas_hydrology, atlas_uv).b * 255.0;
	float kind = mix(fallback_kind, channel_type, smoothstep(0.25, 0.87, channel_type));
	float channel = smoothstep(2.0, 2.9, kind) * (1.0 - smoothstep(3.2, 4.0, kind));
	float peat = smoothstep(3.7, 4.0, kind) * (1.0 - smoothstep(4.4, 5.0, kind));
	float ice = smoothstep(4.25, 5.0, kind);
	vec4 wind = estate_wind(p,seconds,channel);
	float drift = wind.x;
	float fleck = wind.y;
	float swell = sin(dot(p, vec2(0.10, 0.18)) + seconds * 0.72 + drift * 2.7);
	float cross_wave = sin(dot(p, vec2(0.24, -0.07)) - seconds * 0.65 + drift * 2.3);
	float ripple = sin(dot(p, vec2(0.81, 0.63)) + swell * 0.67 + fleck * 1.3 - seconds * (0.85 + channel));
	vec3 normal = normalize(vec3(swell*.034 + ripple*.019 + .10*(wind.z-.5), 1., cross_wave*.034 + .139*(fleck-.5)));
	vec3 view_direction = normalize(eye_position - world_at);
	vec3 reflected = reflect(-view_direction, normal);
	float fresnel = pow(1.0 - clamp(dot(view_direction, normal), 0.0, 1.0), 4.4);
	vec3 shallow = mix(vec3(0.19, 0.57, 0.52), vec3(0.30, 0.62, 0.44), peat);
	shallow = mix(shallow, vec3(0.33, 0.72, 0.77), ice);
	vec3 deep = mix(vec3(0.057, 0.31, 0.44), vec3(0.085, 0.38, 0.41), smoothstep(1.0, 2.0, kind));
	vec3 color = mix(shallow, deep, smoothstep(0.2, 6.5, depth));
	vec3 sky = mix(vec3(0.20, 0.36, 0.67), vec3(0.44, 0.64, 0.79), sun_amount);
	float edge = (1.0 - smoothstep(0.16, 1.04, depth)) * smoothstep(0.49, 0.79, 0.5 * fleck + 0.5 * drift);
	float sun_glint = pow(max(0.0, dot(reflected, normalize(sun_ray))), 104.0);
	float glint = pow(max(0.0, dot(reflected, normalize(moon_ray))), 118.0);
	float moon_amount = (1.0 - sun_amount) * smoothstep(.0,.15,moon_ray.y);
	float refraction = smoothstep(0.68, 0.97, 0.47 + 0.24 * ripple + 0.32 * fleck) * exp(-depth * 0.57);
	float shallows = smoothstep(0.57, 0.88, fleck + ripple * 0.17) * exp(-depth * 0.70) * peat;
	float speck = .62*wind.y + .38*wind.z;
	float near_water = 1.-smoothstep(45.,165.,distance(p,eye_position.xz));
	float sparkle = smoothstep(.71,.855,speck+.07*ripple)*near_water;
	float open_water = 1.-ice;
	float lace = estate_shore(depth,wind,seconds)*(.35+.65*smoothstep(0.,.08,depth));
	float shelf = 1.-smoothstep(.3,2.9,depth);
	color = mix(color,vec3(.026,.31,.58),sun_amount*open_water*smoothstep(.75,4.9,depth)*.69);
	color += vec3(.035,.12,.13)*shelf*open_water*sun_amount*(.75 + wind.w);
	color *= 1.0 + (drift - 0.5) * .20 + (speck-.50)*near_water*.15;
	color = mix(color,sky,fresnel*.68);
	color += vec3(.63,.84,1.)*sparkle*.51*open_water;
	color = mix(color,vec3(.79,.96,.91),lace*.81*open_water);
	color += (sun_glint * (.14+.54*speck) * sun_amount + refraction * .091 + edge * .09 + shallows * .095) * vec3(.77,.87,.80);
	color *= mix(vec3(.33,.48,.66),vec3(1.0),sun_amount);
	return color + vec3(.37,.57,.92) * glint * moon_amount * (.22+.32*fleck);
}
