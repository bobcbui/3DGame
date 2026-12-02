shader_type sky;

// Sample in 3D direction space for continuous clouds across the horizon.
float lattice(vec3 cell) {
    vec3 p = fract(cell * vec3(0.1031, 0.11369, 0.13787));
    p += dot(p, p.yxz + 19.19);
    return fract((p.x + p.y) * p.z);
}
float cloud_noise(vec3 p) {
    vec3 i = floor(p);
    vec3 f = smoothstep(vec3(0.0), vec3(1.0), fract(p));
    float low = mix(mix(lattice(i), lattice(i + vec3(1,0,0)), f.x),
                    mix(lattice(i + vec3(0,1,0)), lattice(i + vec3(1,1,0)), f.x), f.y);
    float high = mix(mix(lattice(i + vec3(0,0,1)), lattice(i + vec3(1,0,1)), f.x),
                     mix(lattice(i + vec3(0,1,1)), lattice(i + vec3(1,1,1)), f.x), f.y);
    return mix(low, high, f.z);
}

void sky() {
    float elevation = clamp(EYEDIR.y, 0.0, 1.0);
    vec3 horizon = vec3(0.78, 0.87, 0.91);
    vec3 zenith = vec3(0.19, 0.49, 0.76);
    vec3 sky_color = mix(horizon, zenith, pow(elevation, 0.48));
    float towards_sun = LIGHT0_ENABLED ? max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0) : 0.0;
    sky_color += vec3(0.21, 0.12, 0.045) * pow(towards_sun, 12.0);
    vec3 p = EYEDIR * vec3(6.0, 11.0, 6.0) + vec3(7.0, 3.0, 9.0);
    float fine = cloud_noise(p * 8.2);
    float density = cloud_noise(p) * 0.52 + cloud_noise(p * 2.07) * 0.29 + cloud_noise(p * 4.17) * 0.14 + fine * 0.05;
    float cloud = smoothstep(0.49, 0.60, density) * smoothstep(0.015, 0.16, elevation);
    vec3 cloud_color = mix(vec3(0.83, 0.87, 0.92), vec3(1.0, 0.96, 0.87), towards_sun);
    cloud_color *= mix(vec3(0.88,0.92,0.96), vec3(1.0), smoothstep(0.49, 0.68, density));
    sky_color = mix(sky_color, cloud_color, cloud * 0.9);
    COLOR = sky_color + vec3(1.0, 0.87, 0.62) * smoothstep(0.99964, 0.9999, towards_sun) * (1.0 - 0.9 * cloud);
}
