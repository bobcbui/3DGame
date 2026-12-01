shader_type canvas_item;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
    vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i+vec2(1,0)), f.x), mix(hash(i+vec2(0,1)), hash(i+vec2(1,1)), f.x), f.y);
}
void fragment() {
    vec2 uv = UV;
    vec3 col = mix(vec3(0.045,0.075,0.15), vec3(0.09,0.20,0.29), 1.0-uv.y);
    float cloud = noise(uv * vec2(6.0,3.0) + vec2(TIME*0.007,0.0));
    cloud += noise(uv * vec2(11.0,7.0)-vec2(TIME*0.004,0.0)) * 0.45;
    float halo = exp(-length((uv-vec2(0.46,0.43))*vec2(2.4,1.6))*2.5);
    col += vec3(0.08,0.15,0.21) * halo * cloud;
    vec2 grid = uv * vec2(150.0,100.0);
    vec2 cell = floor(grid);
    float star = pow(max(0.0, 1.0-length(fract(grid)-0.5)*2.0), 14.0);
    star *= step(0.984, hash(cell));
    col += star * vec3(0.55,0.68,0.75) * (0.7+0.3*sin(TIME+hash(cell)*30.0));
    COLOR = vec4(col,1.0);
}
