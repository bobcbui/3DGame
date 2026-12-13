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

// Use coverage, rather than a fixed outline width, for narrow piping. Thread
// thinner than a pixel fades into the panel as the play camera pulls back.
float edging(float distance_m, float width) {
    float pixel = max(.00028, fwidth(distance_m));
    float aa = min(.49 * pixel, width);
    return min(1., 2. * width / pixel)
         * (1. - smoothstep(max(width - .5 * pixel, 0.), max(.5 * pixel, width) + aa, abs(distance_m)));
}

// A fold has a broad shadow plane and a narrow ridge on its leading edge.
// Use the original pattern coordinates to anchor both on moving limbs.
float pressed_fold(float d, float scale) {
    float blur = max(.16, fwidth(d) / scale);
    float at = d / scale;
    float shade = 1. - smoothstep(.32, .96 + blur, abs(at + .39));
    float ridge = 1. - smoothstep(.16, .55 + blur, abs(at - .42));
    return (.66 * ridge - shade) * (1. - smoothstep(.52, 1.86, blur));
}

vec3 cloth_planes(vec3 base, float fold) {
    return base * (1. + min(fold, 0.) * vec3(.26, .24, .18) + max(fold, 0.) * vec3(.18, .17, .15));
}

float tailored_joints(vec3 p, float hip, float neck, bool on_sleeve) {
    float x = abs(p.x);
    if (on_sleeve) {
        float d = x - .33;
        float side = p.y - neck + .04;
        float elbow = 1. - smoothstep(.014, .082, abs(side + .48 * p.z));
        float fold = pressed_fold(d + .024 + .67 * side + .21 * p.z, .014);
        fold += .85 * pressed_fold(d - .014 - .48 * side - .44 * p.z, .019);
        return elbow * fold;
    }
    float pinch = smoothstep(.014, .084, x) * (1. - smoothstep(.127, .174, x));
    float lift = p.y - hip;
    float fold = pressed_fold(lift - .091 - .47 * (x - .084) + .069 * p.z, .019);
    fold += .9 * pressed_fold(lift - .033 + .32 * (x - .084), .014);
    return fold * pinch;
}

// Three light levels share a cool shadow hue across the base outfits and
// fitted wardrobe. Keep the rims in the light pass so night still reads dark.
vec3 cloth_light(float n, float facing) {
    float mid = smoothstep(-.18, .01, n);
    float key = smoothstep(.29, .47, n);
    float edge = (1. - smoothstep(.03, .27, facing)) * smoothstep(.09, .60, n);
    return mix(vec3(.08, .075, .128), vec3(.46, .435, .51), mid)
        + key * vec3(.45, .46, .42) + edge * vec3(.27, .28, .32);
}

// The jacket and the other fitted pieces share a light pass. Reserve the
// sharpest highlights for zip pulls, snaps and other small metal pieces.
void fitted_lighting(vec3 n, vec3 view, vec3 light, vec3 energy, float metal, float rough,
                     bool ink, inout vec3 diffuse, inout vec3 specular) {
    float incidence = dot(n, light);
    float facing = abs(dot(n, view));
    vec3 halfway = normalize(light + view + vec3(.0001));
    float shine = max(dot(n, halfway), 0.);
    float gloss = smoothstep(.92, .99, shine);
    if (ink) {
        diffuse += energy * cloth_light(incidence, facing);
        specular += energy * gloss * (.062 * (1. - rough) + .56 * metal);
    } else {
        diffuse += energy * max(incidence, 0.);
        specular += energy * pow(shine, mix(42., 6., rough)) * (.13 * (1. - rough) + .39 * metal);
    }
}
