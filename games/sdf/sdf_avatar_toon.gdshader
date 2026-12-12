shader_type spatial;
render_mode specular_disabled;

uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 shadow_tint : source_color = vec4(0.67, 0.65, 0.79, 1.0);
uniform float face_softness : hint_range(0.0, 1.0) = 0.0;
uniform float graphic_highlight : hint_range(0.0, 0.15) = 0.0;
uniform bool neck = false;
uniform bool strand_material = false;
uniform bool trousers = false;
uniform bool denim = false;
uniform bool continuous_top = false;
uniform int jacket_colourway = 0;
uniform vec4 panel_tint : source_color = vec4(1.0);
uniform vec4 hem_tint : source_color = vec4(1.0);
varying vec3 painted_colour;
#include "res://games/sdf/sdf_portrait.gdshaderinc"

float stripe(float coordinate, float centre, float width) {
    float feather = max(fwidth(coordinate) * 0.65, 0.00075);
    return 1.0 - smoothstep(width, width + feather, abs(coordinate - centre));
}

vec3 to_linear(vec3 value) {
    return mix(value / 12.92, pow((value + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), value));
}

void vertex() {
    head_point = VERTEX;
    if (portrait && VERTEX.z < -0.04) {
        // Slight orbital recess around a convex lens, continuous through the cheek.
        vec2 p = (vec2(abs(VERTEX.x), VERTEX.y) - eyes.xy) / eyes.zw;
        float r2 = dot(p, p);
        VERTEX.z += (0.008 * exp(-0.45 * r2) - 0.012 * exp(-1.30 * r2) * (1.0 - blink));
    }
    painted_colour = OUTPUT_IS_SRGB ? COLOR.rgb : to_linear(COLOR.rgb);
}

void fragment() {
    ALBEDO = painted_colour * tint.rgb;
    if (portrait) {
        ALBEDO = paint_portrait(ALBEDO, head_point);
    } else if (neck) {
        float occlusion = 0.38 + 0.62 * smoothstep(1.517, 1.57, head_point.y);
        ALBEDO *= mix(vec3(1.0), vec3(0.69, 0.55, 0.56), occlusion);
    }
    if (continuous_top) {
        // UV and UV2 carry the garment's undeformed surface measurements.
        float sleeve = smoothstep(0.18, 0.82, UV.x);
        float body_edge = UV2.y - (1.204 + abs(UV2.x) * 0.16);
        float feather = max(fwidth(body_edge) * 0.72, 0.00075);
        if (jacket_colourway != 0) {
            float upper_panel = smoothstep(-feather, feather, body_edge);
            float accent_panel = jacket_colourway == 1 ? mix(upper_panel, 1.0, sleeve)
                                                        : (1.0 - upper_panel) * (1.0 - sleeve);
            ALBEDO = mix(ALBEDO, panel_tint.rgb, accent_panel);
            float piping = stripe(body_edge, 0.0, 0.0017) * (1.0 - sleeve);
            piping = max(piping, stripe(UV.y, -0.25, 0.0022) * sleeve);
            ALBEDO = mix(ALBEDO, mix(tint.rgb, panel_tint.rgb, 0.72), piping);
        }
        float hem = (1.0 - smoothstep(0.936, 0.943, UV2.y)) * (1.0 - sleeve);
        float cuff = (1.0 - smoothstep(-0.523, -0.514, UV.y)) * sleeve;
        ALBEDO = mix(ALBEDO, hem_tint.rgb, max(hem, cuff));
        if (jacket_colourway != 0) {
            float trim_line = max(stripe(UV2.y, 0.921, 0.0025) * hem,
                                  stripe(UV.y, -0.536, 0.0024) * cuff);
            ALBEDO = mix(ALBEDO, panel_tint.rgb, trim_line * 0.92);
        }
    }
    if (trousers) {
        float outside = smoothstep(0.019, 0.078, UV.x);
        float knee_light = 1.0 - smoothstep(0.015, 0.083, abs(UV.y + 0.39));
        float centre = 1.0 - smoothstep(0.002, 0.062, abs(UV2.x));
        ALBEDO *= (1.0 - centre * 0.25 - 0.13 * outside) * (1.0 + 0.12 * knee_light);
        float stitch = stripe(UV2.y, 0.001, 0.0018) * outside;
        if (denim) {
            float front = smoothstep(0.015, 0.065, -UV2.y);
            float yoke = stripe(UV.y - 0.28 * UV.x, -0.142, 0.0018) * front;
            float x = abs(UV.x + 0.011);
            float pocket = max(x - 0.042, abs(UV.y + 0.089 - 0.23 * x) - 0.039);
            float back = stripe(pocket, 0.0, 0.0018) * smoothstep(0.055, 0.085, UV2.y);
            stitch = max(stitch, max(yoke, back));
        }
        ALBEDO = mix(ALBEDO, tint.rgb * 1.53, stitch * 0.70);
        ALBEDO *= 1.0 - 0.19 * (1.0 - smoothstep(-0.772, -0.770, UV.y));
    }
    if (strand_material) {
        float root_shade = mix(0.70, 1.0, smoothstep(0.0, 0.22, UV.y));
        float longitudinal = smoothstep(0.05, 0.25, UV.y) * (1.0 - smoothstep(0.81, 1.0, UV.y));
        float width = UV.x + sin(UV.y * 5.0) * 0.09;
        float grooves = 0.5 + 0.5 * cos(width * 17.0);
        float detail = (1.0 - smoothstep(0.13, 0.45, fwidth(width))) * longitudinal;
        float height = (head_point.y - 0.302 - 0.007 * UV.x) / 0.030;
        float painted_band = exp(-height * height);
        float ridge = (1.0 - smoothstep(0.13, 0.92, abs(width))) * painted_band;
        ALBEDO *= root_shade * (1.0 - (0.085 * grooves + 0.27 * pow(abs(UV.x), 2.0)) * detail);
        vec3 band_colour = mix(tint.rgb, vec3(1.0, 0.89, 0.80), 0.22);
        ALBEDO = mix(ALBEDO, band_colour, ridge * (0.18 + graphic_highlight * 3.8));
    }
    ROUGHNESS = 1.0;
    SPECULAR = 0.0;
}

void light() {
    float facing = dot(NORMAL, LIGHT);
    float lit = mix(smoothstep(-0.16,0.30,facing),smoothstep(-0.52,0.72,facing),face_softness);
    if (strand_material) {
        lit = 0.55 * smoothstep(-0.40,0.52,facing) + 0.45 * smoothstep(-0.30,0.90,facing);
    }
    float upper = smoothstep(0.48,0.90,facing);
    vec3 shade = mix(shadow_tint.rgb * 0.35, vec3(0.80), lit);
    shade = mix(shade, vec3(1.0), upper * 0.55);
    // Broad painted accents replace a physically glossy specular lobe.
    float accent = smoothstep(0.72, 0.96, dot(reflect(-LIGHT, NORMAL), VIEW));
    if (continuous_top) {
        shade = mix(shade, vec3(1.0), smoothstep(0.12, 0.82, facing) * 0.18);
        shade += accent * 0.085;
    }
    // Godot applies ALBEDO to accumulated irradiance. LIGHT_COLOR includes PI;
    // multiplying by albedo again or omitting PI destroys material contrast.
    DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (shade + graphic_highlight * accent) * (0.85 / PI);
}
