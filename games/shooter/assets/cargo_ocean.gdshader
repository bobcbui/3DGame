shader_type spatial;
render_mode diffuse_burley;
varying vec3 world_point;
void vertex() {
    world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
    vec2 p = world_point.xz;
    float broad = sin(p.x * 0.14 + p.y * 0.26 + TIME * 0.56) + sin(p.x * 0.32 - p.y * 0.18 + TIME * 0.37);
    float ripple = sin(p.x * 1.7 + p.y * 1.9 + sin(p.x * 0.22 + TIME * 0.3) * 2.9 + TIME * 1.26);
    float smoothness = 1.0 / (1.0 + length(fwidth(p)) * 1.8);
    float shine = smoothstep(0.84, 0.99, ripple) * max(0.0, broad) * smoothness;
    ALBEDO = mix(vec3(0.045, 0.285, 0.43), vec3(0.16, 0.54, 0.63), broad * 0.19 + 0.48) + shine * vec3(0.14,0.18,0.17);
    ROUGHNESS = 0.60;
}
