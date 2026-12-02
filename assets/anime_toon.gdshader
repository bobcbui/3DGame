shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap;
uniform sampler2D strand_gloss : hint_default_black, filter_linear_mipmap;
uniform sampler2D embroidery_tex : source_color, hint_default_transparent, filter_linear_mipmap, repeat_disable;
uniform vec4 embroidery_rect = vec4(0.0);
uniform vec4 tint : source_color = vec4(1.0);
uniform bool hair_material = false;
uniform bool hair_card = false;
uniform bool skin_material = false;
uniform bool face_skin = false;
uniform bool iris_material = false;
uniform bool face_material = false;
uniform bool cloth_material = false;
uniform bool satin_material = false;
uniform float normal_depth = 0.0;
uniform float blush_strength = 0.45;
uniform float direct_light_gain = 1.0;
uniform float alpha_cut = 0.35;
uniform bool wardrobe_hidden = false;

varying float gloss_mask;

void vertex() {
    if (hair_material) {
        float weight = 1.0 - smoothstep(1.36, 1.59, VERTEX.y);
        VERTEX.x += sin(TIME * 1.6 + VERTEX.y * 6.0) * 0.004 * weight;
    }
}

// Soft UV masks follow the painted landmarks through every face morph.
float oval(vec2 uv, vec2 center, vec2 radius) {
    vec2 d = (uv - center) / radius;
    return exp(-dot(d, d) * 1.8);
}

void fragment() {
    if (wardrobe_hidden) discard;
    vec4 tex = texture(albedo_tex, UV);
    if (tex.a < alpha_cut) discard;
    vec3 base = tex.rgb * tint.rgb;
    float value = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
    gloss_mask = 0.0;
    NORMAL_MAP = vec3(0.5, 0.5, 1.0);
    if (normal_depth > 0.0) {
        NORMAL_MAP = texture(normal_tex, UV).rgb;
    }
    NORMAL_MAP_DEPTH = normal_depth;

    if (hair_material) {
        float strand = hair_card ? smoothstep(0.76, 1.0, value) : value;
        base = tint.rgb * mix(0.53, 1.0, strand);
        if (hair_card) {
            float ends = smoothstep(0.66, 1.0, UV.y);
            base *= mix(vec3(0.90, 0.88, 0.93), vec3(1.04, 1.0, 1.01), smoothstep(0.02, 0.46, UV.y));
            base = mix(base, base * vec3(1.08, 0.91, 0.97), ends * 0.58);
            gloss_mask = texture(strand_gloss, UV).r;
        }
    } else if (iris_material) {
        vec2 eye = vec2((fract(UV.x * 2.0) - 0.5) / 0.23, (UV.y - 0.5) / 0.26);
        float pupil = 1.0 - smoothstep(0.43, 0.53, length(eye));
        float edge = smoothstep(0.79, 1.0, length(eye));
        float lower = smoothstep(-0.03, 0.82, eye.y);
        base = tint.rgb * (0.12 + 1.10 * value) * (1.0 - 0.28 * pupil - 0.24 * edge);
        base = mix(base, tint.rgb * 0.78 + vec3(0.12, 0.15, 0.15), 0.38 * lower * (1.0 - edge));
    } else if (skin_material) {
        if (face_skin) {
            vec2 mirrored = vec2(abs(UV.x - 0.5), UV.y);
            float cheek = oval(mirrored, vec2(0.175, 0.64), vec2(0.115, 0.074));
            // Even at the low end, preserve the warm undertone of the authored skin.
            float warmth = max(tex.r - tex.g, 0.0);
            base.gb += vec2(0.80, 0.63) * warmth * cheek * (0.54 - blush_strength);
            float lip = oval(UV, vec2(0.5, 0.755), vec2(0.049, 0.015));
            base *= mix(vec3(1.0), vec3(1.01, 0.84, 0.86), lip * smoothstep(0.09, 0.33, warmth));
        }
        base *= 0.88;
    } else if (cloth_material) {
        if (embroidery_rect.z > 0.0) {
            vec2 patch_uv = (UV - embroidery_rect.xy) / embroidery_rect.zw;
            vec4 thread = texture(embroidery_tex, patch_uv);
            float inside = step(0.0, patch_uv.x) * step(patch_uv.x, 1.0) * step(0.0, patch_uv.y) * step(patch_uv.y, 1.0);
            base = mix(base, thread.rgb * mix(vec3(1.0), tint.rgb, 0.25), thread.a * inside);
            gloss_mask = thread.a * inside;
        }
        // Broad enough for a portrait; fade out before the weave becomes subpixel.
        vec2 weave = UV * vec2(285.0, 360.0);
        vec2 visible = vec2(1.0) - smoothstep(vec2(0.14), vec2(0.5), fwidth(weave));
        vec2 yarn = cos(weave * TAU) * visible;
        base *= 1.0 + dot(yarn, vec2(0.012, 0.007));
    }
    ALBEDO = base;
    ROUGHNESS = 1.0;
}

void light() {
    float incidence = dot(NORMAL, LIGHT);
    float band = face_material ? smoothstep(-0.52, 0.40, incidence)
                               : smoothstep(-0.15, 0.23, incidence);
    float diffuse = mix(face_material ? 0.19 : 0.07, 0.88, band);
    float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
    float rim = pow(1.0 - facing, 3.5) * smoothstep(0.0, 0.65, incidence);
    vec3 light_energy = LIGHT_COLOR * ATTENUATION * direct_light_gain / PI;
    DIFFUSE_LIGHT += light_energy * (diffuse + rim * (hair_material ? 0.23 : 0.10));
    float lit = smoothstep(-0.04, 0.78, incidence);
    if (hair_card) {
        // The painted lobe follows each lock. Light and view shape its intensity.
        float sheen = gloss_mask * (0.23 + 0.77 * lit) * (0.42 + 0.58 * facing);
        SPECULAR_LIGHT += light_energy * mix(tint.rgb, vec3(1.0), 0.40) * sheen * 0.46;
    } else if (cloth_material) {
        float roll = max(dot(NORMAL, normalize(LIGHT + VIEW + vec3(0.0001))), 0.0);
        float sheen = gloss_mask * 0.19 * pow(roll, 9.0);
        if (satin_material) sheen += 0.16 * pow(roll, 14.0);
        SPECULAR_LIGHT += light_energy * lit * sheen;
    }
}
