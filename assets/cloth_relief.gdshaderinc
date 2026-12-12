uniform bool masculine = false;

// height is a bind-space distance in metres. Project its screen derivative
// onto the skinned surface so that the weave rotates with sleeves and hems.
vec3 fabric_normal(vec3 view_position, vec3 surface_normal, float height) {
    vec3 dx = dFdx(view_position);
    vec3 dy = dFdy(view_position);
    vec3 tangent_x = cross(dy, surface_normal);
    vec3 tangent_y = cross(surface_normal, dx);
    float determinant = dot(dx, tangent_x);
    vec3 slope = (dFdx(height)*tangent_x + dFdy(height)*tangent_y)
            * sign(determinant) / max(abs(determinant), 1e-9);
    // Limit glancing-angle slopes where the projected fabric is subpixel.
    slope *= inversesqrt(max(1.0, dot(slope,slope) * 3.0));
    return normalize(surface_normal - slope);
}

// Suppress yarn, ribbing and individual teeth as they become smaller than
// two screen pixels. The input is a phase measured in full turns.
float fabric_wave(float turns) {
    return cos(TAU * turns) * (1.0 - smoothstep(.16, .50, fwidth(turns)));
}

// A raised fold followed by a soft shadow. The distance is in bind metres.
float fabric_tuck(float distance_m) {
    float rise = 1.0 - smoothstep(0.0, .019, abs(distance_m));
    float valley = 1.0 - smoothstep(0.0, .014, abs(distance_m + .013));
    return rise - .72 * valley;
}

// Apply *after* all decorations so the lining and the light panels keep
// their colour in full sun. Don't dim brass or other dark details.
vec3 fabric_pigment(vec3 colour, float metal, bool outdoors) {
    float lightness = dot(colour, vec3(.21, .72, .07));
    float pale = smoothstep(.29, .90, lightness);
    return colour * (1.0 - (outdoors ? .155 : .025) * pale * (1.0 - metal));
}
