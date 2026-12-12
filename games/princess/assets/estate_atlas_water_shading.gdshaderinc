uniform sampler2D atlas_ground : filter_linear, repeat_disable;
uniform sampler2D atlas_hydrology : filter_linear, repeat_disable;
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
	float drift = atlas_ripple_noise(p * 0.13 + vec2(seconds * 0.034, seconds * -0.021));
	float fleck = atlas_ripple_noise(p * 0.57 + vec2(seconds * 0.067, seconds * 0.09));
	float swell = sin(dot(p, vec2(0.10, 0.18)) + seconds * 0.72 + drift * 2.7);
	float cross_wave = sin(dot(p, vec2(0.24, -0.07)) - seconds * 0.65 + drift * 2.3);
	float ripple = sin(dot(p, vec2(0.81, 0.63)) + swell * 0.67 + fleck * 1.3 - seconds * (0.85 + channel));
	vec3 normal = normalize(vec3(swell * 0.043 + ripple * 0.022, 1.0, cross_wave * 0.046));
	vec3 view_direction = normalize(eye_position - world_at);
	vec3 reflected = reflect(-view_direction, normal);
	float fresnel = pow(1.0 - clamp(dot(view_direction, normal), 0.0, 1.0), 4.4);
	vec3 shallow = mix(vec3(0.19, 0.57, 0.52), vec3(0.30, 0.62, 0.44), peat);
	shallow = mix(shallow, vec3(0.33, 0.72, 0.77), ice);
	vec3 deep = mix(vec3(0.057, 0.31, 0.44), vec3(0.085, 0.38, 0.41), smoothstep(1.0, 2.0, kind));
	vec3 color = mix(shallow, deep, smoothstep(0.2, 10.0, depth));
	vec3 sky = mix(vec3(0.20, 0.36, 0.67), vec3(0.44, 0.64, 0.79), sun_amount);
	color = mix(color, sky, fresnel * 0.68);
	float edge = (1.0 - smoothstep(0.16, 1.04, depth)) * smoothstep(0.49, 0.79, 0.5 * fleck + 0.5 * drift);
	float sun_glint = pow(max(0.0, dot(reflected, normalize(sun_ray))), 104.0);
	float glint = pow(max(0.0, dot(reflected, normalize(moon_ray))), 118.0);
	float moon_amount = (1.0 - sun_amount) * smoothstep(.0,.15,moon_ray.y);
	float refraction = smoothstep(0.68, 0.97, 0.47 + 0.24 * ripple + 0.32 * fleck) * exp(-depth * 0.57);
	float shallows = smoothstep(0.57, 0.88, fleck + ripple * 0.17) * exp(-depth * 0.70) * peat;
	// Broken sky reflection on small wind ripples. The streaks run across
	// the line of sight and dissolve into the distance instead of aliasing.
	vec2 axis = normalize((eye_position.xz-p)+vec2(.0001));
	vec2 across = vec2(axis.y,-axis.x);
	vec2 drift_uv = p+vec2(.08,-.16)*seconds+vec2(.24,.07)*swell;
	float cap = atlas_ripple_noise(drift_uv*vec2(1.4,5.6));
	float broken = atlas_ripple_noise(drift_uv*vec2(4.7,1.3)+vec2(3.3,7.6));
	float speck = mix(cap,broken,smoothstep(.24,.82,abs(across.y)));
	float near_water = 1.-smoothstep(45.,165.,distance(p,eye_position.xz));
	float sparkle = smoothstep(.845,.993,speck+.11*(fleck-.4)+.07*ripple)*near_water;
	float open_water = 1.-ice;
	float lace = 1.-smoothstep(.07,.55,depth+.14*(fleck-.5));
	color = mix(color,vec3(.03,.34,.57),sun_amount*open_water*smoothstep(.75,3.9,depth)*.61);
	color *= 1.0 + (drift - 0.5) * .20 + (speck-.50)*near_water*.15;
	color += vec3(.63,.84,1.)*(sparkle*.51+lace*(.09+.25*speck))*open_water;
	color += (sun_glint * .68 * sun_amount + refraction * .091 + edge * .21 + shallows * .095) * vec3(.77,.87,.80);
	color *= mix(vec3(.33,.48,.66),vec3(1.0),sun_amount);
	return color + vec3(.37,.57,.92) * glint * moon_amount * (.22+.32*fleck);
}
