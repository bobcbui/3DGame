// The opening is in the animated head's axes: inner radii X/Z, band height, centre Z.
uniform vec4 hat_opening = vec4(0.0);
uniform mat4 head_from_mesh = mat4(1.0);
varying float band_distance;

float fit_under_hat(inout vec3 p) {
    if (hat_opening.x <= 0.0) return -1.0;
    vec3 local = (head_from_mesh * vec4(p, 1.0)).xyz;
    vec3 fitted = local;
    vec2 centre = vec2(0.0, hat_opening.w);
    vec2 delta = local.xz - centre;
    float radius = length(delta / hat_opening.xy);
    float height = local.y - hat_opening.z;
    // Guide an outlying ponytail down before it reaches the band. Bangs and
    // ends below the temples keep their original length and spring animation.
    float outside = smoothstep(0.69, 1.18, radius);
    float upper = smoothstep(-0.23, 0.06, height);
    float sides_and_back = smoothstep(-0.080, -0.016, local.z);
    fitted.y -= (0.074 + max(0.0, 0.15 - hat_opening.z)) * outside * upper * sides_and_back;
    height = fitted.y - hat_opening.z;
    vec2 tucked = delta / max(1.0, radius);
    float blend = mix(0.38, 1.0, smoothstep(-0.13, 0.0, height));
    fitted.xz = centre + mix(delta, tucked, blend);
    p += transpose(mat3(head_from_mesh)) * (fitted - local);
    return height;
}
