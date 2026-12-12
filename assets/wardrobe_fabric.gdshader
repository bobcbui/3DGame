shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

#include "res://assets/garment_fit.gdshaderinc"
#include "res://assets/cloth_relief.gdshaderinc"

uniform vec4 dye : source_color;
uniform vec4 trim : source_color;
uniform int design;
uniform float hip;
uniform float neck;
uniform float foot;
uniform float sleeve;
uniform bool outdoor_fabric = false;
uniform bool illustrated = false;

varying vec3 rest_position;

void vertex() {
    rest_position = vec3(UV, UV2.x);
    VERTEX += NORMAL * cloth_ease(rest_position, design < 6 ? design : 10, vec3(hip, neck, foot));
    if (illustrated && design == 0) {
        // Taper the puffed sleeve into the wrist. Keep the original elbow
        // allowance and the additive fit for large builds.
        float arm = smoothstep(0.15, 0.27, abs(UV.x));
        float elbow = 1.0 - smoothstep(0.0, 0.075, abs(abs(UV.x) - 0.34));
        float cuff = smoothstep(sleeve - 0.064, sleeve - 0.020, abs(UV.x));
        VERTEX -= NORMAL * arm * (0.016 - 0.006 * elbow + 0.002 * cuff);
        // A stiff zipper bridges the fitted front panels instead of sinking
        // between them. Fade the extra ease to zero at the neck and hem.
        float zip = 1.0 - smoothstep(0.0, 0.074, abs(UV.x));
        float support = 1.0 - smoothstep(0.018, 0.079, abs(UV.y - neck + 0.146));
        float bridge = zip * support * smoothstep(0.032, 0.068, -UV2.x);
        VERTEX.x += 0.82 * UV.x * bridge;
        VERTEX.z -= 0.019 * bridge;
    }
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
    float roughness = 0.90;
    float reflectance = 0.14;
    float metal = 0.0;
    float relief = 0.0;
    if (design <= 2) {
        float hem = hip - 0.049;
        float collar = mix(neck - 0.052 + min(x, 0.073) * 0.47, neck + 0.115, smoothstep(0.065, 0.119, x));
        if (p.y < hem || x > sleeve || p.y > collar) discard;
        float cuff = step(sleeve - 0.027, x);
        float ribbing = max(cuff, step(p.y, hem + 0.024));
        base *= mix(1.0, 0.72 + 0.07 * cos(p.x * 410.0 + p.y * 210.0), ribbing);
        float collar_band = step(collar - 0.017, p.y) * (1.0 - smoothstep(0.086, 0.124, x));
        base = mix(base, trim.rgb, max(collar_band, cuff * 0.78));
        if (design == 1) {
            roughness = 0.96;
            reflectance = 0.08;
            vec2 thread = p.xy * vec2(94.0, 118.0);
            vec2 sharp = 1.0 - smoothstep(vec2(0.16), vec2(0.52), fwidth(thread));
            float braid = cos((thread.x + 0.19 * cos(thread.y * 3.14159)) * TAU) * sharp.x;
            base *= 1.0 + braid * 0.037 + cos(thread.y * TAU) * sharp.y * 0.016;
            relief += .00045 * braid;
            float cable = stripe(abs(p.x) - 0.084 - 0.008 * cos((p.y - hip) * 51.0), 0.003);
            float raised_cable = cable * smoothstep(0.0, 0.045, abs(p.z));
            base *= 1.0 + 0.085 * raised_cable;
            relief += .00085 * raised_cable;
            float dropped_seam = stripe(x - 0.196 + 0.16 * (neck - p.y), 0.0012);
            base *= 1.0 - 0.085 * dropped_seam * smoothstep(neck - 0.25, neck - 0.13, p.y);
        } else {
            float shoulder = smoothstep(neck - 0.20, neck - 0.035, p.y);
            roughness = mix(0.69, 0.49, shoulder);
            reflectance = mix(0.31, 0.43, shoulder);
            float panel = smoothstep(0.140, 0.158, x);
            base = mix(base, dye.rgb * (design == 0 ? 1.29 : 0.64), panel * (1.0 - cuff) * (1.0 - collar_band));
            if (p.z < -0.032) {
                float zipper = stripe(p.x, 0.0060);
                float teeth = stripe(p.x, 0.0026) * (0.54 + 0.33 * step(0.47, fract(p.y * 215.0)));
                base = mix(base, dye.rgb * 0.43, zipper * 0.91);
                base = mix(base, trim.rgb, teeth);
                metal = .68*teeth;
                relief += .00065*teeth - .00036*zipper;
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
        roughness = design == 5 ? .94 : (design == 4 ? .84 : .88);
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
            float flap = smoothstep(hip-.170,hip-.162,p.y) * (1.0-smoothstep(hip-.152,hip-.146,p.y)) * inset;
            base = mix(base, dye.rgb*0.75, flap);
            float snap = length(vec2(x-0.112,p.y-hip+.157));
            float fastener = 1.0-smoothstep(.002,.0038,snap);
            base = mix(base, vec3(.53,.42,.27),fastener);
            metal = .68*fastener;
            relief += .0008*fastener + .00055*flap;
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
        float facing = smoothstep(0.036, 0.061, p.y) * (1.0 - smoothstep(-0.004, 0.016, p.z));
        float tongue = 1.0 - smoothstep(0.015, 0.031, abs(x - 0.057));
        float leather = max(toe, 0.60 * facing * tongue) * (1.0 - sole);
        roughness = mix(0.74, 0.42, leather);
        reflectance = mix(0.18, 0.48, leather);
        float shoe_v = p.z + 0.070;
        float lace_band = smoothstep(-0.005, 0.003, shoe_v) * (1.0 - smoothstep(0.060, 0.070, shoe_v));
        float lace = min(abs(fract(shoe_v * 42.0 + (x-0.057)*21.0)-0.5),
                         abs(fract(shoe_v * 42.0 - (x-0.057)*21.0)-0.5));
        base = mix(base, mix(trim.rgb, vec3(0.91, 0.84, 0.69), 0.62),
                   facing * tongue * lace_band * (1.0 - smoothstep(0.065, 0.15, lace)));
    }
    if (design == 0 && !illustrated) {
        float yoke_line = neck - 0.125 - 0.20*min(x,0.22);
        float shoulder = smoothstep(yoke_line-0.002, yoke_line+0.002, p.y);
        float sleeve_insert = smoothstep(0.23,0.26,x) * (1.0-smoothstep(sleeve-0.07,sleeve-0.035,x));
        float inset = max(shoulder*0.77, sleeve_insert*0.55);
        base = mix(base, mix(vec3(0.96,0.92,0.80),trim.rgb,0.17), inset*0.74);
        base = mix(base, trim.rgb, stripe(p.y-yoke_line,0.002)*0.75);
    } else if (design == 1) {
        // Raised pairs of travelling stitches down the front of the knit.
        float panel = abs(x-0.066);
        float cable = stripe(panel - (0.009+0.008*cos((p.y-hip)*65.0)),0.0024);
        float trough = stripe(panel - (0.013+0.008*cos((p.y-hip)*65.0)),0.002);
        float facing = smoothstep(0.028,0.068,-p.z);
        base *= 1.0 + (0.24*cable-0.16*trough)*facing;
    } else if (design == 2) {
        float arm = step(0.22,x)*step(x,sleeve-0.038);
        float piping = stripe(x-0.29-0.23*(neck-p.y),0.004)
                     + stripe(x-0.309-0.23*(neck-p.y),0.0018);
        base = mix(base, mix(trim.rgb,dye.rgb,0.24),piping*arm*0.82);
        float chest_yoke = p.y-neck+0.112+0.22*x;
        base = mix(base, dye.rgb*0.57,0.48*smoothstep(0.0,0.012,chest_yoke));
    } else if (design >= 3 && design <= 5) {
        float leg = clamp((p.y-foot)/max(hip-foot,0.01),0.0,1.0);
        float knee_distance = (leg-.48)*8.0;
        float knee = exp(-knee_distance*knee_distance);
        float front = smoothstep(0.004,0.050,-p.z);
        if (design == 3) {
            base *= 1.0 + 0.24*knee*front;
            base = mix(base, trim.rgb, stripe(leg-0.80-0.42*(x-0.08),0.002)*front*0.36);
        } else if (design == 4) {
            float panel = smoothstep(0.30,0.34,leg)*(1.0-smoothstep(0.54,0.57,leg))*front;
            base *= 1.0 - 0.19*panel;
            float bar = stripe(leg-0.36-0.39*(x-0.08),0.0022)+stripe(leg-0.52+0.39*(x-0.08),0.0022);
            base = mix(base, trim.rgb,bar*front*0.42);
        } else {
            float track = x - mix(0.074,0.15,leg);
            float binding = stripe(track,0.0046) + stripe(track + 0.014,0.0018);
            base = mix(base, mix(trim.rgb,vec3(0.91),0.36),binding*0.63);
        }
    }
    // Construction details on the reverse remain visible from the play camera.
    if (p.z > 0.020 && design < 3) {
        float yoke = stripe(p.y - neck + 0.137 + 0.16*min(x,0.18), 0.0016);
        base = mix(base, trim.rgb, yoke * smoothstep(0.024,0.058,p.z) * 0.48);
    } else if (p.z > 0.026 && design >= 3 && design <= 5) {
        vec2 pocket_uv = vec2(x-0.068, p.y-hip+0.090);
        float edge = pocket(vec2(pocket_uv.x, pocket_uv.y+0.22*abs(pocket_uv.x)), vec2(0.033,0.034));
        float seam = stripe(edge, 0.0015);
        float flap = stripe(pocket_uv.y-0.020+abs(pocket_uv.x)*0.19,0.0013);
        base = mix(base, trim.rgb, (seam*0.54+flap*0.33*step(edge,0.0)) * (design == 5 ? 0.52 : 1.0));
    } else if (design >= 6 && p.z > 0.015) {
        float heel = stripe(p.y - 0.051 - 0.18*abs(x-0.058), 0.0024);
        base = mix(base, trim.rgb, heel*0.73);
    }
    if (outdoor_fabric) {
        float pale = smoothstep(.36,.90,dot(base,vec3(.21,.72,.07)));
        base *= 1.0-.12*pale;
        reflectance *= 1.0-.55*pale;
        roughness = mix(roughness,.94,.65*pale);
    }
    // Broader folds follow elbow and knee bends. Resolve fine twill only while
    // its diagonal yarn remains larger than a pixel in the portrait camera.
    if (design < 6) {
        float leg = clamp((p.y-foot)/max(hip-foot,.01),0.0,1.0);
        float joint_distance = design < 3 ? (x-.325)*19.0 : (leg-.46)*9.0;
        float joint = exp(-joint_distance*joint_distance);
        float fold = design<3 ? x*87.0+p.z*42.0+p.y*20.0 : p.y*72.0+x*33.0+p.z*28.0;
        float fibre = (p.y+.67*p.x-.31*p.z)*375.0;
        float thread = cos(fibre*TAU)*(1.0-smoothstep(.14,.49,fwidth(fibre)));
        float fold_ridge = joint * cos(fold);
        relief += .00145*fold_ridge + .00013*thread;
        base *= 1.0 + .016*thread + .026*fold_ridge;
        roughness = clamp(roughness+.035*thread-.045*fold_ridge,.3,1.0);
        NORMAL = fabric_normal(VERTEX, NORMAL, relief * length(MODEL_MATRIX[1].xyz));
    }
    if (illustrated) {
        if (design == 0) {
            // Keep the Victoria colourway's pale yoke and the original mint
            // lower panel. All boundaries are in the standing bind pose.
            vec3 ivory = mix(trim.rgb, vec3(1.0, 0.97, 0.85), 0.62);
            vec3 jade = dye.rgb * vec3(0.39, 0.59, 0.53);
            float front = smoothstep(0.024, 0.060, -p.z);
            float panel = p.y - neck + 0.111 - min(0.028, x * x * 1.38);
            float arm = smoothstep(0.130, 0.177, x);
            float yoke = max(arm, smoothstep(-0.002, 0.002, panel));
            float raglan = stripe(x - 0.056 - 0.64 * (neck - p.y), 0.0015);
            float placket = stripe(p.x, 0.006) * front;
            float opening = stripe(p.y - hip - 0.062 - (x - 0.071) * 0.76, 0.0045)
                          * step(0.054, x) * step(x, 0.126) * front;
            float band = min(p.y - hip + 0.049, sleeve - x);
            float rib = 1.0 - smoothstep(0.029, 0.032, band);
            float collar = neck - 0.052 + min(x, 0.073) * 0.47 - p.y;
            rib = max(rib, (1.0 - smoothstep(0.014, 0.017, collar)) * (1.0 - smoothstep(0.070, 0.090, x)));
            vec3 pale = mix(dye.rgb, ivory, 0.57);
            base = mix(base, pale, yoke * 0.92);
            base *= 1.0 - 0.22 * raglan * yoke;
            base = mix(base, ivory, stripe(panel - 0.004, 0.0014) * (1.0 - arm));
            base = mix(base, jade, max(opening, rib));
            float sleeve_band = stripe(x - 0.317, 0.004) + stripe(x - 0.330, 0.0015);
            base = mix(base, ivory, max(sleeve_band, rib * stripe(band - 0.015, 0.003)));
            base = mix(base, jade * 0.61, placket);
            base = mix(base, vec3(0.91, 0.63, 0.27), stripe(p.x, 0.0022) * front);
            vec2 badge = p.xy - vec2(0.076, neck - 0.078);
            float mark = stripe(badge.y + abs(badge.x) * 0.85 - 0.007, 0.0022);
            base = mix(base, jade, front * mark * (1.0 - smoothstep(0.012, 0.015, abs(badge.x))));
        }
        float rim = 1.0 - smoothstep(0.0, 0.57, abs(dot(NORMAL, VIEW)));
        base *= 1.0 - rim * 0.19;
        EMISSION = base * (0.135 + 0.12 * metal);
    }
    ALBEDO = base;
    METALLIC = metal;
    ROUGHNESS = mix(roughness,.38,metal);
    SPECULAR = reflectance;
}
