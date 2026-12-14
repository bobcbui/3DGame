// Shape is normalized chest, hip and build. Use bind-space landmarks so a bent
// elbow or knee carries its ease with it. Distances are in source-model metres.
uniform vec3 fit_shape = vec3(0.0);
uniform float waistband_room = 0.0;
uniform int original_cut = -1;
uniform bool pleated_short_skirt = false;
uniform vec3 fit_landmarks = vec3(0.0);
uniform float shoulder_room = 0.0;

float cloth_ease(vec3 p, int cut, vec3 anchors) {
    float x = abs(p.x);
    float hip_y = anchors.x;
    float chest = fit_shape.x;
    float hip = fit_shape.y;
    float build = fit_shape.z;
    if (cut == 10) {
        float ankle = smoothstep(anchors.z - 0.027, anchors.z + 0.029, p.y);
        return ankle * smoothstep(-0.090, -0.023, p.z) * build * 0.007;
    }
    float waist = 1.0 - smoothstep(0.047, 0.125, abs(p.y - hip_y));
    // 0 windbreaker, 1 knit, 2 structured jacket; 6 dress, 7 vest, 8 skirt, 9 tie.
    if (cut <= 2 || cut == 6 || cut == 7 || cut == 9) {
        float t = (p.y - hip_y) / max(anchors.y - hip_y, 0.1);
        float trunk = 1.0 - smoothstep(0.125, 0.21, x);
        float front = 1.0 - smoothstep(-0.066, -0.008, p.z);
        float bib = smoothstep(0.28, 0.59, t) * (1.0 - smoothstep(0.72, 1.0, t));
        float bridge = 1.0 - smoothstep(0.018, 0.11, x);
        float slack = cut == 0 ? 0.022 : (cut == 2 || cut == 6 ? 0.014 : 0.006);
        float loose_body = max(-build, 0.0) * slack + max(build, 0.0) * slack * 0.36;
        float chest_ease = max(chest, 0.0) * (0.004 + bridge * (slack + 0.008)) + max(-chest, 0.0) * slack;
        float torso = trunk * (front * bib * chest_ease + (1.0 - smoothstep(0.60, 0.97, t)) * loose_body);
        if (cut == 9) return front * bib * max(chest, 0.0) * 0.025;
        float arm = smoothstep(0.13, 0.24, x) * (1.0 - smoothstep(0.38, 0.51, x));
        float sleeve = arm * (loose_body + (cut == 0 ? 0.008 : 0.0));
        // Pad the seam shared by the original coat and upper sleeve. Its
        // front edge otherwise cuts into the arm during an extended reach.
        if (shoulder_room > 0.0) {
            float height = p.y - anchors.y;
            float cap = smoothstep(.065, .114, x) * (1.0 - smoothstep(.202, .275, x));
            sleeve += shoulder_room * cap * smoothstep(-.23, -.15, height) * (1.0 - smoothstep(-.055, .0, height));
        }
        float hem = trunk * waist * (waistband_room + max(hip, 0.0) * slack * 0.36);
        float skirt = cut == 6 ? (1.0 - smoothstep(-0.075, 0.025, p.y - hip_y)) * slack * abs(hip) : 0.0;
        return max(0.0, torso + sleeve + hem + skirt);
    }
    // Fit the seat, thigh and calf separately. Keep the waistband and ankle opening seated.
    float leg = (p.y - anchors.z) / max(hip_y - anchors.z, 0.1);
    float seat = smoothstep(0.57, 0.85, leg) * (1.0 - smoothstep(1.00, 1.09, leg));
    float leg_panel = smoothstep(0.08, 0.25, leg) * (1.0 - smoothstep(0.73, 0.98, leg));
    float slack = cut == 4 ? 0.020 : (cut == 5 || cut == 8 ? 0.012 : 0.006);
    float seat_ease = (0.70 * max(-hip, 0.0) + 0.42 * max(hip, 0.0) + 0.30 * abs(build)) * slack;
    float leg_ease = (max(-build, 0.0) + 0.30 * max(build, 0.0) + 0.25 * abs(hip)) * slack;
    float outside_leg = smoothstep(0.018, 0.071, x);
    return seat * seat_ease + leg_panel * outside_leg * (leg_ease + (cut == 4 ? 0.006 : 0.0));
}

vec3 garment_offset(vec3 bind_point, vec3 normal) {
    if (pleated_short_skirt) {
        // Coincident vertices across a crisp pleat have different normals.
        // Move them together and taper the effect at the stitched waistband.
        vec3 outward = vec3(bind_point.x, 0.0, bind_point.z);
        float band = 1.0 - .88 * smoothstep(-.05, .01, bind_point.y - fit_landmarks.x);
        normal = outward * band / max(length(outward), .001);
    }
    vec3 offset = normal * cloth_ease(bind_point, original_cut, fit_landmarks);
    if (original_cut == 6) {
        // On the dress the sleeve and bodice normals face each other.
        // Give the sewn edge room sideways without puffing up the sleeve.
        vec3 seam = abs(vec3(abs(bind_point.x) - .110, bind_point.y - fit_landmarks.y + .130, bind_point.z));
        vec3 falloff = vec3(1.) - smoothstep(vec3(.022, .027, .023), vec3(.064, .071, .073), seam);
        offset.x += sign(bind_point.x) * .007 * falloff.x * falloff.y * falloff.z;
    }
    return offset;
}

