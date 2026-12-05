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
