// The original long cuts are skinned to the head. Keep bangs and temples
// free, then arc the back over the carry handle before releasing the tips.
void drape_over_pack(inout vec3 p, vec3 rest, float eye, float skinned_z) {
    float drop = eye - rest.y;
    float back = smoothstep(0.006, 0.094, rest.z);
    float around = smoothstep(-0.030, 0.252, drop);
    // The pack rotates forward with the chest during a run. The skinned
    // displacement gives us the lean without uploading another bone matrix.
    float lean = clamp(rest.z - skinned_z, 0.0, 0.095);
    float rise = 0.098 * smoothstep(-0.064, 0.288, drop);
    float reach = 0.152 + 0.67 * (0.155 - rest.z) + 0.25 * lean;
    p.z += back * reach * around;
    p.y += back * (rise + 0.565 * lean * smoothstep(-0.047, 0.259, drop));
    p.x += rest.x * (0.27 * around * (1.0 - back) * smoothstep(-0.024, 0.020, rest.z));
}

// Both the skinned cards and swept locks supply an eye-relative rest position.
// Broad colour and the broken ribbon of reflected light span several locks.
void painted_hair(vec3 dye, vec3 p, float across, float along, float variation,
                  float sheen, float facing, out vec3 pigment, out vec3 sheen_light) {
    float value = dot(dye, vec3(0.24, 0.66, 0.10));
    float dark = 1.0 - smoothstep(0.16, 0.56, OUTPUT_IS_SRGB ? value : sqrt(value));
    float phase = dot(p.xz, vec2(52.0, 32.0));
    float arch = p.y + min(0.024, 1.45 * p.x * p.x);
    float lift = smoothstep(-0.055, 0.108, arch);
    // Fade strands and sharp facets before they become narrower than one pixel.
    float detail = 1.0 - smoothstep(0.06, 0.28, fwidth(across));
    float comb = across * 8.0 + 0.85 * sin(phase + along * 4.0);
    float bundles = sin(comb);
    float hairline = cos(2.35 * comb + bundles);
    float strands = (0.047 * bundles + 0.031 * hairline) * detail;
    float contour = 1.0 - smoothstep(0.0, 0.72, abs(facing));
    float tip = smoothstep(0.68, 1.0, along);
    vec3 undertone = mix(vec3(0.96, 0.89, 0.85), vec3(1.0, 0.96, 0.97), dark);
    pigment = dye * mix(undertone, vec3(1.0, 0.99, 0.975), lift);
    pigment *= 0.97 + 0.24 * variation + strands + 0.06 * tip - 0.11 * contour;
    // The crown has a stronger, irregular highlight. Long tails pick up
    // a fainter second reflection further down the same curve.
    float h = arch - 0.101 + 0.007 * sin(phase) + detail * (0.004 * bundles + 0.002 * hairline);
    float edge = max(0.0012, 0.6 * fwidth(arch));
    float facet = smoothstep(-0.22, 0.69, sin(comb * 0.83 + phase));
    float accent = 1.0 - smoothstep(0.001, edge + 0.0035 + 0.008 * facet, abs(h));
    float wash = 1.0 - smoothstep(0.003, 0.045, abs(h));
    float reflection = wash * 0.41 + accent * detail * (0.14 + 1.07 * facet);
    float bend = p.y + 0.136 + 0.011 * bundles * detail + 0.03 * sin(phase * 0.46);
    reflection += (1.0 - smoothstep(0.0, 0.074, abs(bend))) * (0.26 + 0.56 * facet * detail);
    reflection += smoothstep(0.12, 0.30, -p.y) * (0.12 + 0.34 * tip);
    vec3 glaze = mix(dye, mix(vec3(1.0, 0.86, 0.68), vec3(0.70, 0.65, 0.76), dark), 0.50);
    float glow = sheen * (0.25 * contour + reflection) * (0.84 + 0.16 * dark);
    sheen_light = pigment * 0.116 + glaze * glow * (OUTPUT_IS_SRGB ? 1.0 : 0.65);
    sheen_light += vec3(0.036, 0.038, 0.058) * dark * (0.5 + 0.5 * lift) * (OUTPUT_IS_SRGB ? 1.0 : 0.18);
}

vec3 hair_irradiance(float incidence, float facing) {
    float band = mix(smoothstep(-0.40, 0.52, incidence), smoothstep(-0.30, 0.90, incidence), 0.45);
    float rim = pow(1.0 - facing, 3.5) * smoothstep(0.0, 0.65, incidence);
    return mix(vec3(0.12, 0.10, 0.164), vec3(0.91), band) + rim * 0.14;
}
