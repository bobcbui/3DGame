shader_type spatial;
render_mode specular_disabled;

uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 shadow_tint : source_color = vec4(0.67, 0.65, 0.79, 1.0);
uniform float face_softness : hint_range(0.0, 1.0) = 0.0;
uniform float graphic_highlight : hint_range(0.0, 0.15) = 0.0;
uniform bool neck = false;
uniform vec4 strand_tips : source_color = vec4(1.0);
uniform bool portrait_cut = false;
uniform float gradient_depth = 0.0;
uniform bool strand_material = false;
uniform float strand_light_gain = 0.85;
uniform float fringe_height = 0.302;
uniform vec3 tip_displacement = vec3(0.0);
uniform vec3 strand_lead = vec3(0.0);
uniform bool rib_collar = false;
uniform bool sole = false;
uniform bool shoe = false;
uniform bool zipper = false;
uniform bool trousers = false;
uniform bool denim = false;
uniform bool continuous_top = false;
uniform int jacket_colourway = 0;
uniform vec4 panel_tint : source_color = vec4(1.0);
uniform vec4 hem_tint : source_color = vec4(1.0);
varying vec3 painted_colour;
#include "res://engine/rendering/sdf_portrait.gdshaderinc"
#include "res://assets/anime_hair.gdshaderinc"

float stripe(float coordinate, float centre, float width) {
    float feather = max(fwidth(coordinate) * 0.65, 0.00075);
    return 1.0 - smoothstep(width, width + feather, abs(coordinate - centre));
}

vec3 to_linear(vec3 value) {
    return mix(value / 12.92, pow((value + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), value));
}

void vertex() {
    head_point = VERTEX;
    if (strand_material) {
        float length_mask = 1.0 - smoothstep(fringe_height - 0.10, fringe_height - 0.05, VERTEX.y);
        // UV2.y marks a sweep with an authored root-to-tip motion weight.
        float bend = UV2.y > 0.5 ? UV2.x : smoothstep(0.47, 1.0, UV.y) * mix(0.20, 1.0, length_mask);
        // Keep the roots pinned and the authored tip trajectory intact.
        vec3 swing = tip_displacement * bend + strand_lead * (4.0 * bend * (1.0 - bend));
        swing.z = max(0.0, swing.z);
        VERTEX += swing;
    }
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
    if (sole) {
        float rubber = 1.0 - smoothstep(-0.518, -0.516, head_point.y);
        ALBEDO *= 1.18 - 0.40 * rubber;
        ALBEDO *= 1.0 - 0.33 * stripe(head_point.y, -0.503, 0.002);
    } else if (shoe) {
        float front = 1.0 - smoothstep(-0.126, -0.071, head_point.z);
        float facing = head_point.z - abs(head_point.x) * 0.43 + 0.122;
        float seam = stripe(facing, 0.0, 0.0025);
        float heel = stripe(head_point.z, 0.040, 0.0025);
        ALBEDO *= 1.0 - 0.38 * max(seam, heel) + 0.12 * front;
    }
    if (rib_collar) {
        float across = atan(head_point.z - 0.007, head_point.x);
        float rib = 0.5 + 0.5 * cos(94.0 * across);
        ALBEDO = mix(ALBEDO, vec3(0.96, 0.91, 0.79), stripe(head_point.y, 1.500, 0.0038));
        ALBEDO *= 1.0 - 0.19 * rib * (1.0 - smoothstep(0.011, 0.038, fwidth(across)));
    }
    if (zipper) {
        float tooth = cos(head_point.y * 1075.0) * (1.0 - smoothstep(0.0015, 0.004, fwidth(head_point.y)));
        ALBEDO *= (1.0 - 0.38 * smoothstep(0.0014, 0.0038, abs(head_point.x))) * (1.0 + tooth * 0.24);
    }
    if (continuous_top) {
        // UV and UV2 carry the garment's undeformed surface measurements.
        float sleeve = smoothstep(0.18, 0.82, UV.x);
        float slope = jacket_colourway == 1 ? -0.19 : 0.16;
        float body_edge = UV2.y - (1.251 + abs(UV2.x) * slope);
        float feather = max(fwidth(body_edge) * 0.72, 0.00075);
        if (jacket_colourway != 0) {
            float upper_panel = smoothstep(-feather, feather, body_edge);
            float accent_panel = jacket_colourway == 1 ? mix(upper_panel, 1.0, sleeve)
                                                        : (1.0 - upper_panel) * (1.0 - sleeve);
            ALBEDO = mix(ALBEDO, panel_tint.rgb, accent_panel);
            float piping = stripe(body_edge, 0.0, 0.0017) * (1.0 - sleeve);
            piping = max(piping, stripe(UV.y, -0.25, 0.0022) * sleeve);
            ALBEDO = mix(ALBEDO, mix(tint.rgb, panel_tint.rgb, 0.50), piping);
            float raglan = abs(UV2.x) + (UV2.y - 1.48) * 0.70;
            float seam = stripe(raglan, 0.070, 0.0015) * smoothstep(1.29, 1.37, UV2.y);
            ALBEDO *= 1.0 - 0.21 * seam;
        }
        float hem = (1.0 - smoothstep(0.960, 0.965, UV2.y)) * (1.0 - sleeve);
        float cuff = (1.0 - smoothstep(-0.523, -0.514, UV.y)) * sleeve;
        ALBEDO = mix(ALBEDO, hem_tint.rgb, max(hem, cuff));
        if (jacket_colourway != 0) {
            float trim_line = max(stripe(UV2.y, 0.944, 0.0025) * hem,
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
        vec3 rest = head_point - vec3(0.0, fringe_height - 0.084, 0.0);
        float variation = (COLOR.r - 0.952) * 6.0 - UV.x * UV.x * 0.45;
        float sheen = clamp((graphic_highlight - 0.02) / 0.06, 0.0, 1.0);
        vec3 dye = tint.rgb;
        if (gradient_depth > 0.0) {
            dye = mix(dye, strand_tips.rgb, smoothstep(-.015, gradient_depth, -rest.y));
        }
        painted_hair(dye, rest, UV.x, UV.y, variation,
                     sheen, dot(NORMAL, VIEW), ALBEDO, EMISSION);
        if (portrait_cut) {
            // A broad light plane, a smaller folded plane, then a dark seam.
            // Ink width is in pixels, so it vanishes when a lock is too thin.
            float u = UV.x;
            float v = UV.y;
            float aa = clamp(fwidth(u), .018, .38);
            float visible = 1. - smoothstep(.13,.36,aa);
            float flow = u + .22 * sin(4.6*v + .1) - .08;
            float fold = smoothstep(.53-aa, .58+aa, abs(flow));
            float shadow = 1.-smoothstep(.25,.42,abs(dot(NORMAL,VIEW)));
            float seam = smoothstep(.948-1.2*aa,.985,abs(u)) * visible;
            float lit = smoothstep(-.028,.053,rest.y+.015*sin(41.*rest.x));
            float root = smoothstep(.14,.195,rest.y);
            vec3 side = mix(vec3(.57,.43,.49),vec3(.56,.6,.82),smoothstep(.04,.22,dye.b-dye.r+.08));
            vec3 ink = dye * side;
            vec3 paint = mix(dye, ink, .49*fold+.22*shadow+.23*root+.14*(1.-lit));
            paint *= 1. + .13*variation;
            // One head-space reflection breaks into brush points on the ridges.
            float crest = rest.y - .089 + .74*rest.x*rest.x + .007*abs(u) + .005*sin(42.*rest.x);
            float light = 1.-smoothstep(.003,.0048+fwidth(crest),abs(crest));
            float tip = 1.-smoothstep(.72,.96,abs(u));
            float sliver = 1.-smoothstep(.01,.017+aa,abs(flow+.54));
            float fine = sliver * smoothstep(.42,.86,v) * visible;
            paint += (dye*.21+vec3(.096,.094,.124)) * (.25+.7*sheen) * (light*tip + fine*.52);
            paint = mix(paint, ink*.49, seam*.87);
            ALBEDO = mix(ALBEDO,paint,.91);
            EMISSION = paint * .18;
            if (UV2.y > 1.5) {
                ALBEDO = painted_colour;
                EMISSION = painted_colour * .24;
            }
        }
    }
    // A broad transition keeps shapes readable under flat ambient fill.
    float facing_view = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
    float contour = 1.0 - smoothstep(0.0, 0.84, facing_view);
    if (continuous_top || trousers || rib_collar || shoe || sole) {
        ALBEDO *= vec3(1.065) - contour * vec3(0.30, 0.29, 0.25);
    } else if (portrait) {
        ALBEDO *= 1.0 - contour * 0.12;
    }
    ROUGHNESS = strand_material ? 0.88 : 1.0;
    SPECULAR = strand_material ? 0.5 : 0.0;
}

void light() {
    float facing = dot(NORMAL, LIGHT);
    // Godot applies ALBEDO to accumulated irradiance. LIGHT_COLOR includes PI;
    // multiplying by albedo again or omitting PI destroys material contrast.
    if (strand_material) {
        DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * hair_irradiance(facing, clamp(dot(NORMAL, VIEW), 0.0, 1.0))
                         * (strand_light_gain / PI);
    } else {
        float lit = mix(smoothstep(-0.16,0.30,facing),smoothstep(-0.52,0.72,facing),face_softness);
        float upper = smoothstep(0.48,0.90,facing);
        vec3 shade = mix(shadow_tint.rgb * 0.35, vec3(0.80), lit);
        shade = mix(shade, vec3(1.0), upper * 0.55);
        // Broad painted accents replace a physically glossy specular lobe.
        float accent = smoothstep(0.72, 0.96, dot(reflect(-LIGHT, NORMAL), VIEW));
        if (continuous_top) {
            shade = mix(shade, vec3(1.0), smoothstep(0.12, 0.82, facing) * 0.18);
            shade += accent * 0.085;
        }
        DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (shade + graphic_highlight * accent) * (0.85 / PI);
    }
}
