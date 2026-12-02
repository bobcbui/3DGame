shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform vec4 dye : source_color;
uniform vec4 trim : source_color;
uniform int design;
uniform float hip;
uniform float neck;
uniform float foot;
uniform float sleeve;

varying vec3 rest_position;

void vertex() {
    rest_position = vec3(UV, UV2.x);
}

float stripe(float distance_to_center, float width) {
    float edge = max(fwidth(distance_to_center), 0.0007);
    return 1.0 - smoothstep(width, width + edge, abs(distance_to_center));
}

float pocket(vec2 point, vec2 half_size) {
    vec2 edges = abs(point) - half_size;
    return max(edges.x, edges.y);
}

void fragment() {
    vec3 p = rest_position;
    float x = abs(p.x);
    vec3 base = dye.rgb;
    if (design <= 2) {
        float hem = hip - 0.049;
        float collar = mix(neck - 0.052 + min(x, 0.073) * 0.47, neck + 0.017, smoothstep(0.064, 0.126, x));
        if (p.y < hem || x > sleeve || p.y > collar) discard;
        float cuff = step(sleeve - 0.027, x);
        float ribbing = max(cuff, step(p.y, hem + 0.024));
        base *= mix(1.0, 0.72 + 0.07 * cos(p.x * 410.0 + p.y * 210.0), ribbing);
        float collar_band = step(collar - 0.017, p.y) * (1.0 - smoothstep(0.086, 0.124, x));
        base = mix(base, trim.rgb, max(collar_band, cuff * 0.78));
        if (design == 1) {
            vec2 thread = p.xy * vec2(94.0, 118.0);
            vec2 sharp = 1.0 - smoothstep(vec2(0.16), vec2(0.52), fwidth(thread));
            base *= 1.0 + dot(cos(thread * TAU) * sharp, vec2(0.045, 0.021));
        } else {
            float panel = smoothstep(0.140, 0.158, x);
            base = mix(base, dye.rgb * (design == 0 ? 1.29 : 0.64), panel * (1.0 - cuff) * (1.0 - collar_band));
            if (p.z < -0.032) {
                float zipper = stripe(p.x, 0.0060);
                float teeth = stripe(p.x, 0.0026) * (0.54 + 0.33 * step(0.47, fract(p.y * 215.0)));
                base = mix(base, dye.rgb * 0.43, zipper * 0.91);
                base = mix(base, trim.rgb, teeth);
                float pocket_opening = stripe(p.y - hip - 0.062 - (x - 0.071) * 0.76, 0.0032)
                    * step(0.054, x) * step(x, 0.126);
                base = mix(base, dye.rgb * 0.57, pocket_opening);
                if (design == 2 && p.x > 0.0) {
                    float badge = pocket(vec2(p.x - 0.094, p.y - neck + 0.136), vec2(0.023, 0.011));
                    base = mix(base, trim.rgb * 0.81, 1.0 - smoothstep(-0.001, 0.002, badge));
                }
            }
        }
    } else if (design <= 5) {
        if (p.y < foot + 0.009 || p.y > hip + 0.052 || x > 0.205) discard;
        base *= mix(1.04, 0.79, smoothstep(0.076, 0.146, x));
        float waist = step(hip + 0.019, p.y);
        float cuff = step(p.y, foot + 0.042);
        base = mix(base, dye.rgb * 0.67, waist);
        base = mix(base, design == 5 ? trim.rgb * 0.72 : dye.rgb * 0.72, cuff);
        if (design == 4 && p.z < 0.018) {
            float cargo = pocket(vec2(x - 0.112, p.y - hip + 0.194), vec2(0.026, 0.055));
            float inset = 1.0 - smoothstep(-0.003, 0.002, cargo);
            float top_stitch = stripe(p.y - hip + 0.151, 0.003) * inset;
            base = mix(base, dye.rgb * 1.30, inset * 0.68);
            base = mix(base, trim.rgb * 0.64, stripe(cargo, 0.0015) * 0.55 + top_stitch * 0.40);
        } else {
            float stitch = stripe(x - mix(0.071, 0.135, clamp((p.y - foot) / 0.60, 0.0, 1.0)), 0.0017);
            base = mix(base, trim.rgb * 0.77, stitch * 0.42 * (1.0 - waist) * (1.0 - cuff));
        }
    } else {
        float sole = 1.0 - smoothstep(0.018, 0.026, p.y);
        base = mix(base, trim.rgb * 0.83, sole);
        float welt = stripe(p.y - 0.027, 0.0018);
        base = mix(base, trim.rgb * 1.14, welt * 0.65);
        float toe = 1.0 - smoothstep(-0.105, -0.065, p.z);
        base = mix(base, dye.rgb * 1.38, toe * (1.0 - sole) * 0.65);
        float crossbar = stripe(p.z + (design == 7 ? 0.061 : 0.046), 0.005);
        float upper = smoothstep(0.035, 0.063, p.y) * step(0.031, x) * step(x, 0.077);
        base = mix(base, trim.rgb, upper * crossbar);
    }
    ALBEDO = base;
    ROUGHNESS = design < 6 ? 0.91 : 0.73;
}
