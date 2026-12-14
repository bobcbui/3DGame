shader_type spatial;
render_mode cull_disabled, specular_disabled;

#include "res://assets/garment_fit.gdshaderinc"
#include "res://assets/cloth_relief.gdshaderinc"
#include "res://assets/hat_hair.gdshaderinc"
#include "res://assets/anime_hair.gdshaderinc"

uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap;
uniform sampler2D strand_map : hint_default_white, filter_linear_mipmap;
uniform sampler2D embroidery_tex : source_color, hint_default_transparent, filter_linear_mipmap, repeat_disable;
uniform vec4 embroidery_rect = vec4(0.0);
uniform vec4 tint : source_color = vec4(1.0);
uniform bool illustrated = false;
uniform bool crown_underlay = false;
uniform int coat_panel = 0;
uniform bool hair_material = false;
uniform bool hair_card = false;
uniform bool wearing_pack = false;
uniform bool sculpted_hair = false;
uniform bool hair_clip = false;
uniform bool skin_material = false;
uniform bool face_skin = false;
uniform bool masculine_face = false;
uniform bool masculine_mouth = false;
uniform bool iris_material = false;
uniform bool face_material = false;
uniform bool cloth_material = false;
uniform bool outdoor_fabric = false;
uniform bool satin_material = false;
uniform float normal_depth = 0.0;
uniform float hair_sheen : hint_range(0.0, 1.0) = 0.48;
uniform float iris_pattern : hint_range(0.0, 1.0) = 0.0;
uniform float iris_gloss : hint_range(0.0, 1.0) = 0.5;
uniform float pupil_size : hint_range(0.0, 1.0) = 0.5;
uniform vec4 lip_color : source_color = vec4(0.73, 0.45, 0.49, 1.0);
uniform float lip_tint : hint_range(0.0, 1.0) = 0.42;
uniform float freckles : hint_range(0.0, 1.0) = 0.0;
uniform float blush_strength = 0.45;
uniform float direct_light_gain = 1.0;
uniform float sunlit_skin_gain = 1.0;
uniform float alpha_cut = 0.35;
uniform bool wardrobe_hidden = false;

uniform float fringe_eye_height = 1.48;

uniform vec2 fringe_scale = vec2(1.0);
varying float gloss_mask;
varying vec3 lock_axis;
varying float neck_blend;
varying vec3 detail_bind;

void vertex() {
    if (original_cut >= 0) VERTEX += garment_offset(CUSTOM0.xyz, NORMAL);
    band_distance = -1.0;
    detail_bind = (illustrated && (original_cut >= 0 || face_skin || hair_card)) ? CUSTOM0.xyz : vec3(0.0);
    neck_blend = 0.0;
    if (illustrated && skin_material && !face_skin) {
        float h = VERTEX.y - fringe_eye_height;
        neck_blend = smoothstep(-0.145, -0.092, h) * (1.0 - smoothstep(0.06, 0.15, abs(VERTEX.x)));
    }
    lock_axis = MODELVIEW_NORMAL_MATRIX * BINORMAL;
    if (hair_material) {
        if (crown_underlay && !hair_card) {
            // Recess the front of the cap behind the authored fringe.
            float front = 1. - smoothstep(-.095,-.04,CUSTOM0.z);
            float edge = 1. - smoothstep(.062,.116,CUSTOM0.y-fringe_eye_height);
            // Tuck the cap inside the authored temples and nape. A full
            // hemisphere otherwise leaves a hard horizontal bar below the ears.
            float tuck = 1. - smoothstep(-.035, .084, CUSTOM0.y - fringe_eye_height);
            VERTEX -= NORMAL * (.013 * edge + .014 * tuck);
            VERTEX.z += .009 * front * edge;
            // Indent the hairline at the part rather than drawing a straight fringe.
            float part = abs(CUSTOM0.x + .023);
            VERTEX.y += (1.-smoothstep(.0,.044,part)) * front * edge * .017;
        }
        if (hair_card && !sculpted_hair) {
            // Keep the roots seated and allow longer, lower locks a little more travel.
            float loose = smoothstep(.26,.98,UV.y)*(1.0-smoothstep(-.19,.04,CUSTOM0.y-fringe_eye_height));
            float breeze = TIME*1.55 + CUSTOM0.z*10.0 + CUSTOM0.x*8.0;
            VERTEX.x += .0045*loose*sin(breeze);
            VERTEX.z += .0019*loose*cos(breeze+.8);
        }
        if (hair_clip) {
            // Seat the crossed barrettes on the outside of the swept temple lock.
            VERTEX += vec3(.012,.001,-.010);
        }
        vec3 skinned = VERTEX;
        band_distance = fit_under_hat(VERTEX);
        if (wearing_pack && hair_card && !sculpted_hair) {
            // Let the lower locks leave the hat band before meeting the pack.
            VERTEX = mix(skinned, VERTEX, smoothstep(-0.180, 0.090, CUSTOM0.y - fringe_eye_height));
            VERTEX.y = mix(skinned.y, VERTEX.y, smoothstep(-0.012, 0.108, CUSTOM0.y - fringe_eye_height));
            drape_over_pack(VERTEX, CUSTOM0.xyz, fringe_eye_height, skinned.z);
        }
    }
}

// Soft UV masks follow the painted landmarks through every face morph.
float oval(vec2 uv, vec2 center, vec2 radius) {
    vec2 d = (uv - center) / radius;
    return exp(-dot(d, d) * 1.8);
}

// Tailoring follows bind-space landmarks, including the moving coat tails.
vec3 coat_colour(vec3 cloth, vec3 p) {
    vec3 thread = vec3(0.94, 0.69, 0.37);
    vec3 jade = vec3(0.20, 0.67, 0.62);
    if (!OUTPUT_IS_SRGB) {
        thread = pow(thread, vec3(2.2));
        jade = pow(jade, vec3(2.2));
    }
    float x = abs(p.x);
    if (coat_panel == 1) {
        float along = clamp((p.y - 0.58) / 0.76, 0.0, 1.0);
        cloth *= mix(vec3(0.68, 0.72, 0.83), vec3(1.09, 1.10, 1.19), along);
        float inset = max(edging(x - 0.280, 0.011), edging(x - 0.447, 0.032));
        cloth = mix(cloth, cloth * vec3(0.58, 0.82, 0.88), inset);
        float sleeve = edging(abs(x - 0.280) - 0.011, 0.0011) + edging(x - 0.448, 0.0016);
        float seam = edging(p.y - 1.215 + x * 0.55, 0.0015) * (1.0 - smoothstep(0.14, 0.175, x));
        cloth = mix(cloth, thread, 0.64 * sleeve + 0.43 * seam);
        // Overlapping sleeve guards, a folded waist and pleated tails.
        float arm = smoothstep(.164, .208, x);
        float fold = mix(tailored_joints(p, .958, 1.33, false), tailored_joints(p, .958, 1.33, true), arm);
        float skirt = 1. - smoothstep(.879, .960, p.y);
        float dart = x - .104 - .082 * (.98 - p.y);
        cloth = cloth_planes(cloth, fold + skirt * pressed_fold(dart, .021));
        cloth *= 1. - .34 * edging(p.y - .946, .009) * (1. - arm);
        float band = x - .40 - .41 * (p.y-1.27);
        cloth = mix(cloth, jade * .62, edging(band, .012) * .74 * arm);
        cloth = mix(cloth, thread, arm * edging(band - .012, .0018));
        float hem = p.y - .626 + x * .082;
        float star = abs(x - .128) + .51 * abs(hem - .07);
        cloth = mix(cloth, thread, edging(hem - .014, .002) * skirt);
        cloth = mix(cloth, thread, edging(star - .020, .002));
        if (p.z > 0.03) {
            // A split compass rose sits between the shoulder blades.
            float d = x * 1.48 + abs(p.y - 1.195);
            float emblem = edging(d - 0.053, 0.0025) + edging(d - 0.034, 0.0016);
            float rays = edging(abs(p.y - 1.195) - 0.009 + x * 0.60, 0.0017);
            float edge = edging(p.y - 0.617 + 0.31 * x, 0.002);
            cloth = mix(cloth, jade, 0.82 * (1.0 - smoothstep(0.013, 0.017, d)));
            cloth = mix(cloth, thread, clamp(emblem + rays + edge, 0.0, 1.0));
        }
    } else if (coat_panel == 2) {
        float d = abs(p.y - 1.266) + x * 1.26;
        float piping = max(edging(d - 0.026, 0.0025), edging(p.y - 1.14 + x * 1.4, 0.0015));
        cloth *= vec3(0.78, 1.04, 1.15) * (0.68 + 0.45 * smoothstep(0.68, 1.28, p.y));
        cloth = mix(cloth, jade, 1.0 - smoothstep(0.009, 0.014, d));
        float inset = abs(x - .064 + (p.y-.73)*.17);
        float tails = 1. - smoothstep(.93,.965,p.y);
        cloth = mix(cloth, cloth * vec3(.58,.62,.80), tails * smoothstep(.004,.009,inset));
        piping += tails * edging(inset - .008,.0016);
        float pin = x + abs(p.y - 1.266) * .74;
        cloth = mix(cloth, mix(thread, jade, step(p.x,.0)), .74 * edging(pin,.008));
        cloth = mix(cloth, thread, min(1., piping));
    } else if (coat_panel == 3) {
        float edge = edging(abs(p.y - 0.9715) - 0.011, 0.0009) * step(x, 0.15);
        float trim = edging(x - 0.507, 0.0017);
        float lapel = x - .079 - (p.y-1.211)*.31;
        float facing = smoothstep(.055,.105,-p.z) * (1. - smoothstep(.098,.121,x));
        cloth *= 1. - .46 * smoothstep(-.012,.021,lapel) * facing;
        trim = max(trim, .75 * edging(lapel, .0019) * facing);
        float belt = abs(p.y - .972) + .43 * abs(x - .095);
        trim = max(trim, edging(belt-.012,.0025));
        cloth = mix(cloth * vec3(0.78, 0.78, 0.93), thread, 0.72 * max(edge, trim));
    } else {
        cloth *= 1.10 + 0.24 * smoothstep(-.55,.26,sin(p.y*68.+p.x*21.));
    }
    return cloth;
}

vec3 original_outfit(vec3 cloth, vec3 p) {
    float x = abs(p.x);
    vec3 gold = vec3(.96,.72,.39);
    if (!OUTPUT_IS_SRGB) gold = pow(gold, vec3(2.2));
    if (original_cut == 6) {
        // The dress has a raised front overskirt and a pair of bell sleeves.
        float hem = p.y - .717;
        float panel = smoothstep(.19,.26,length(p.xz)) * (1. - smoothstep(.86,.98,p.y));
        float phase = 12. * atan(p.x, -p.z) + .55 * hem;
        float pleat = smoothstep(.38,.92,cos(phase));
        float waist = 1. - smoothstep(.067,.15,abs(p.y-1.05));
        float forearm = smoothstep(.22,.45,x);
        float fold = pressed_fold(x-.445-.55*(p.y-1.33),.023);
        fold += pressed_fold(x-.481+.31*(p.y-1.33),.018);
        cloth = cloth_planes(cloth, panel * (.41-1.22*pleat) + .55 * forearm * fold);
        float lace = edging(hem - .063 - .012*cos(phase),.0022)*panel;
        float band = edging(x - .508, .003) + .7*edging(x - .498,.0016);
        cloth = mix(cloth, gold, clamp(lace + band, 0., 1.));
        cloth *= mix(vec3(1.),vec3(.92,.81,.93),smoothstep(.33,.8,waist)*.52);
    } else if (original_cut == 7) {
        float hem = p.y-.941;
        float chest = x - .91*(p.y-1.239);
        float vest = 1. - smoothstep(.124,.150,x);
        float border = edging(chest,.0028) * smoothstep(1.234,1.245,p.y) * vest;
        border = max(border, edging(x + .88 * abs(p.y-1.239),.010));
        float bar = edging(hem-.011, .0026) + .57*edging(hem-.022, .0013);
        float sleeve = edging(x-.232,.0041) + .74*edging(x-.220,.0019);
        cloth = cloth_planes(cloth, tailored_joints(p,.958,1.329,false));
        cloth = mix(cloth, gold, .69*clamp(bar + border + sleeve,0.,1.));
    } else if (original_cut == 8 && !masculine) {
        float band = edging(p.y-.775,.0037) + .61*edging(p.y-.789,.0015);
        cloth = mix(cloth*1.18, gold, .68*band);
    } else if (original_cut == 8) {
        float calf = 1. - smoothstep(.21,.28,p.y);
        float fold = pressed_fold(p.y-.47-.42*x,.022) + pressed_fold(p.y-.46+.32*x,.022);
        cloth = cloth_planes(cloth, .64*fold - .85*calf);
    } else if (original_cut == 10) {
        float welt = edging(p.y - .026, .0021);
        float boot = edging(p.y - .135 + .39*abs(x-.058), .004) * smoothstep(.0,.038,-p.z);
        cloth = mix(cloth,gold,.82*max(welt,boot));
    } else if (original_cut == 9) {
        float clasp = abs(p.y-1.315) + .73*x;
        cloth = mix(cloth,gold,edging(clasp-.010,.002));
    }
    return cloth;
}

void fragment() {
    if (wardrobe_hidden || band_distance > 0.003) discard;
    if (hair_card && crown_underlay) discard;
    vec2 sample_uv = UV;
    vec2 eye = vec2(0.0);
    float pupil_radius = mix(0.32, 0.60, pupil_size);
    if (iris_material) {
        // Remap the painted pupil while pinning the outer iris to its original edge.
        vec2 center = vec2(UV.x < 0.5 ? 0.25 : 0.75, 0.5);
        vec2 extent = vec2(0.115, 0.26);
        eye = (UV - center) / extent;
        float r = length(eye);
        if (r < 1.0) {
            float painted_r = r < pupil_radius ? r * 0.46 / pupil_radius
                    : mix(0.46, 1.0, (r - pupil_radius) / (1.0 - pupil_radius));
            sample_uv = center + extent * eye * (painted_r / max(r, 0.00001));
        }
    }
    vec4 tex = texture(albedo_tex, sample_uv);
    if (skin_material) tex.rgb = OUTPUT_IS_SRGB ? vec3(.975,.855,.796) : vec3(.948,.701,.597);
    if (tex.a < alpha_cut) discard;
    vec3 base = tex.rgb * tint.rgb;
    float value = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
    gloss_mask = 0.0;
    NORMAL_MAP = vec3(0.5, 0.5, 1.0);
    float fibre_density = .5;
    if (hair_card) {
        vec4 strand_data = texture(strand_map, UV);
        fibre_density = strand_data.a;
        vec2 tangent_xy = strand_data.rg * 2.0 - 1.0;
        NORMAL_MAP = vec3(strand_data.rg, 0.5 + 0.5 * sqrt(max(0.0, 1.0 - dot(tangent_xy, tangent_xy))));
        gloss_mask = strand_data.b;
    } else if (normal_depth > 0.0) {
        NORMAL_MAP = texture(normal_tex, UV).rgb;
    }
    // In the illustrated rig the silhouette and the painted highlight carry
    // the locks. Keep just enough surface relief to catch side lighting.
    NORMAL_MAP_DEPTH = illustrated && hair_material ? normal_depth * .34 : normal_depth;

    if (hair_clip) {
        base = mix(vec3(.040,.035,.046),vec3(.105,.093,.112),value);
    } else if (hair_material) {
        float tone = hair_card ? smoothstep(.56,.985,value) : value;
        base = tint.rgb * mix(vec3(.53,.46,.43),vec3(1.00,.98,.95),tone);
        if (hair_card && !illustrated) {
            float root = 1.0-smoothstep(.025,.36,UV.y);
            base *= mix(vec3(1.0),vec3(.85,.79,.76),root);
            base *= 1.0+.20*(fibre_density-.50);
            if (sculpted_hair) {
                float bundle = .5 + .5*cos((UV.x + .04*sin(UV.y*5.0))*37.7);
                base *= .90 + .15*bundle;
                gloss_mask *= .75 + .25*bundle;
            }
        }
    } else if (iris_material) {
        float r = length(eye);
        float edge = smoothstep(0.76, 1.0, r);
        float iris = smoothstep(pupil_radius - 0.04, pupil_radius + 0.06, r) * (1.0 - edge);
        float lower = smoothstep(-0.15, 0.83, eye.y);
        vec3 jewel = tint.rgb * (0.17 + 1.03 * value);
        base = jewel * mix(vec3(0.73, 0.76, 0.89), vec3(1.0), lower) * (1.0 - 0.27 * edge);
        float ring_distance = (r - 0.69) * 5.5;
        float crescent = exp(-ring_distance * ring_distance) * lower * iris;
        base += (.20*tint.rgb + vec3(.026,.065,.075))*crescent*mix(.12,1.88,iris_gloss);
        // A curved corneal normal over the iris lets the reflection move
        // with the light and camera while the painted catchlights stay in place.
        vec2 lens = eye*max(0.0,1.0-r*r)*.43;
        NORMAL_MAP = vec3(.5+.5*lens.x,.5-.5*lens.y,.5+.5*sqrt(max(.01,1.0-dot(lens,lens))));
        NORMAL_MAP_DEPTH = 1.0;
        base *= 1.0 - .22*edge;
        base *= mix(.84, 1.0, smoothstep(pupil_radius-.06, pupil_radius+.02, r));
        base *= mix(vec3(.78,.84,.94),vec3(1.0),smoothstep(-.64,.28,eye.y));
        if (!illustrated) {
            float spokes = cos(atan(eye.y, eye.x + 0.00001) * 21.0 + r * 6.0);
            base *= 1.0 + 0.026 * spokes * iris * (1.0 - smoothstep(0.035, 0.13, fwidth(r)));
        }
    } else if (masculine_mouth) {
        // Keep the closed lip line matte and the tooth layer recessed in shadow.
        float enamel = (1.0 - smoothstep(.42,.5,UV.x)) * (1.0 - smoothstep(.44,.50,UV.y));
        base = mix(base,vec3(.25,.14,.12),enamel*.72);
    } else if (skin_material) {
        if (face_skin) {
            vec2 mirrored = vec2(abs(UV.x - 0.5), UV.y);
            float lid = oval(mirrored,vec2(.132,.551),vec2(.086,.029));
            float temple = oval(mirrored,vec2(.263,.56),vec2(.083,.113));
            base *= mix(vec3(1.0),vec3(.83,.745,.78),(.65*lid+.46*temple)*(masculine_face ? .45 : 1.0)*(illustrated ? .84 : 1.0));
            float cheek = oval(mirrored, vec2(0.175, 0.64), vec2(0.115, 0.074));
            // Even at the low end, preserve the warm undertone of the authored skin.
            float warmth = max(tex.r - tex.g, 0.0);
            base.gb += vec2(0.80, 0.63) * warmth * cheek * (0.54 - blush_strength);
            if (freckles > 0.0) {
                // Scatter a few spots over the cheeks and bridge of the nose in face UV space.
                vec2 grid = UV * vec2(46.0, 55.0);
                vec2 cell = floor(grid);
                vec3 seed = fract(sin(vec3(dot(cell, vec2(27.1, 93.7)), dot(cell, vec2(45.3, 17.9)),
                        dot(cell, vec2(21.7, 63.1)))) * 4271.53);
                vec2 offset = fract(grid) - mix(vec2(0.2), vec2(0.8), seed.xy);
                float radius = mix(0.035, 0.145, seed.z);
                float pixel = max(0.015, length(fwidth(grid)) * 0.45);
                float spot = 1.0 - smoothstep(radius - pixel, radius + pixel, length(offset));
                float bridge = oval(mirrored, vec2(0.0, 0.645), vec2(0.065, 0.026));
                float coverage = max(cheek, bridge * 0.52) * smoothstep(0.28, 0.68, seed.z);
                base *= mix(vec3(1.0), vec3(0.53, 0.35, 0.31), spot * coverage * freckles / (1.0 + pixel * pixel));
            }
            float lip = oval(UV, vec2(0.5, 0.754), vec2(0.059, 0.019));
            float painted = smoothstep(0.04, 0.30, warmth);
            vec3 lipstick = lip_color.rgb * tint.rgb * mix(0.68, 1.32, value);
            base = mix(base, lipstick, lip * painted * lip_tint * 0.93);
            if (masculine_face) {
                float eyelid = oval(mirrored,vec2(.144,.553),vec2(.094,.059));
                base.gb += vec2(.31,.25)*warmth*eyelid;
                float lip_highlight = oval(UV,vec2(.5,.769),vec2(.030,.012))*smoothstep(.70,.95,value);
                base = mix(base,lip_color.rgb*tint.rgb,lip_highlight*(illustrated ? .35 : .52));
            }
            float nose = oval(UV, vec2(0.5, 0.665), vec2(0.032, 0.034));
            base *= mix(vec3(1.0), vec3(1.015, 0.956, 0.95), nose * blush_strength);
            base *= mix(vec3(1.0), vec3(1.045,.965,.94), cheek*blush_strength);
            gloss_mask = (masculine_face ? .21 : .54)*lip*painted+(illustrated ? .10 : .21)*nose;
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
        if (outdoor_fabric) {
            float pale = smoothstep(.38,.93,dot(base,vec3(.21,.72,.07)));
            base *= 1.0-.09*pale;
        }
        // Broad enough for a portrait; fade out before the weave becomes subpixel.
        vec2 weave = UV * vec2(285.0, 360.0);
        vec2 visible = vec2(1.0) - smoothstep(vec2(0.14), vec2(0.5), fwidth(weave));
        vec2 yarn = cos(weave * TAU) * visible;
        base *= 1.0 + dot(yarn, vec2(0.012, 0.007));
    }
    // The rest-pose bake adds short contact shadows at collars and overlapping locks.
    vec3 contact = COLOR.rgb;
    if (skin_material) {
        // Keep painted occlusion under the fringe and chin, with some warm
        // indirect fill where overlapping geometry would otherwise turn grey.
        contact = mix(vec3(.18,.10,.075), vec3(1.0), contact);
    }
    // Hybrid portrait palette. Preserve authored occlusion at the hairline
    // and neck while keeping the shaded side warm under a blue sky.
    if (illustrated) {
        if (skin_material) {
            float shadow = 1.0 - contact.g;
            vec3 peach = vec3(1.0, 0.73, 0.68);
            contact = mix(contact, peach, shadow * (face_skin ? 0.28 : 0.50));
            base *= vec3(1.11, 1.09, 1.07);
            if (face_skin) {
                // Face and fringe share bind-space coordinates. Follow the
                // hair morph around the same 7 cm anchor as the geometry.
                float h = detail_bind.y - fringe_eye_height;
                float u = 0.5 + (detail_bind.x + 0.002) / (0.20 * fringe_scale.x);
                float edge = .042 - .024 * abs(cos(u * 15.)) - .035 * abs(u - .5);
                edge += min(0.0, edge - 0.07) * (fringe_scale.y - 1.0);
                // The cropped underlayer no longer casts its original pointed
                // shadows. Use a soft, curved contact band under the new locks.
                if (crown_underlay) edge = .055 - .064 * abs(u - .5);
                float blur = clamp(0.002 + fwidth(h) + fwidth(edge) * 0.38, 0.002, 0.009);
                float projected = smoothstep(edge - 0.007 - blur, edge - 0.007 + blur, h);
                projected *= smoothstep(0.022, 0.065, -detail_bind.z) * smoothstep(-0.008, 0.011, h);
                contact *= mix(vec3(1.0), vec3(0.93, 0.81, 0.80), projected);
                vec2 half_uv = vec2(abs(UV.x - 0.5), UV.y);
                float cheek = oval(half_uv, vec2(0.174, 0.637), vec2(0.132, 0.085));
                base.gb += vec2(0.22, 0.15) * max(0.0, tex.r - tex.g) * cheek * tint.gb;
                // Hold the face in a warm midtone. Keep the animated lip seam
                // on the skinned UVs and leave the eye sockets and freckles intact.
                float plane = smoothstep(.35,.57,UV.y) * (1.-smoothstep(.21,.39,half_uv.x));
                float mouth = abs(UV.y-.754+.002*pow(half_uv.x/.05,2.));
                float aa = clamp(fwidth(UV.y), .0006, .004);
                float line = (1.-smoothstep(.001,.002+aa,mouth))*(1.-smoothstep(.038,.048,half_uv.x));
                vec3 foundation = tint.rgb * (OUTPUT_IS_SRGB ? vec3(.90,.762,.70) : vec3(.79,.573,.478));
                foundation *= 1. - vec3(.01,.12,.10)*cheek*blush_strength;
                // Fold the bridge into two narrow planes with a single lit edge.
                vec2 tip = vec2((UV.x - .5) * 2., UV.y - .669);
                float blade = abs(tip.x - .18*tip.y) + .59 * abs(tip.y);
                float nose = 1.-smoothstep(.010-aa,.011+aa,blade);
                float lit = smoothstep(-aa,aa,tip.x - .14*tip.y);
                foundation *= 1. - mix(vec3(.34,.48,.46),vec3(.06,.21,.19),lit)*nose;
                foundation = mix(foundation, lip_color.rgb * .30, line * (.84+.14*lip_tint));
                base = mix(base, foundation, plane * (.82 - freckles*cheek*.72));
                // A cool shadow under the fringe, warm reflected light at
                // the temple and the painted inner folds of the ear.
                float side = smoothstep(.165,.36,half_uv.x);
                base *= mix(vec3(1.),vec3(.99,.88,.86),side);
                base *= COLOR.rgb;
                float blush = oval(half_uv, vec2(.157,.631), vec2(.10,.061));
                base *= 1.-vec3(.0,.12,.09)*blush*(.24+blush_strength);
                gloss_mask *= .04;
            }
            // Keep a single painted shadow under the chin. Original body
            // textures have a darker baked collar than the face atlas.
            vec3 neck = tint.rgb * (OUTPUT_IS_SRGB ? vec3(0.90, 0.71, 0.64) : vec3(0.79, 0.46, 0.37));
            base = mix(base, neck, 0.61 * neck_blend);
            contact = mix(contact, vec3(1.0), 0.56 * neck_blend);
            float collar = smoothstep(.53,.85,neck_blend);
            base *= mix(vec3(1.),vec3(.84,.65,.62),collar*neck_blend);
            // Keep some warm fill in the shadows. Compress the palest tones
            // before the outdoor skylight washes out lips and cheek colour.
            vec3 fill = vec3(0.196, 0.174, 0.180);
            if (outdoor_fabric) {
                float pale = smoothstep(0.48, 0.84, dot(base, vec3(0.21, 0.72, 0.07)));
                base *= 1.0 - pale * 0.12;
                fill = mix(vec3(0.365, 0.330, 0.320), vec3(0.292, 0.245, 0.238), pale);
            }
            EMISSION = base * contact * fill;
        } else if (iris_material) {
            // Anchor the dark pupil and the upper lid shadow in the iris UV frame.
            float r = length(eye);
            float aa = clamp(fwidth(r), .018, .16);
            float detail = 1.0 - smoothstep(.042, .18, fwidth(r));
            float pupil = smoothstep(pupil_radius - aa, pupil_radius + aa, r);
            float edge = 1.0 - smoothstep(.82 - aa, .99 + aa, r);
            float lower = smoothstep(-.35,.82,eye.y);
            float sunband = smoothstep(-.03-aa,.09+aa,eye.y-.11+.20*eye.x*eye.x);
            // Brighten dark presets without clipping the lower iris to white.
            float ceiling = max(tint.r,max(tint.g,tint.b));
            vec3 dye = max(tint.rgb*1.15-ceiling*.15,vec3(.0));
            dye *= mix(1.68,1.09,smoothstep(.14,.70,ceiling));
            vec3 shade = dye * vec3(.23,.26,.41) + vec3(.008,.014,.035);
            vec3 light = dye * vec3(1.16,1.29,1.21) + vec3(.014,.032,.04);
            vec3 gem = mix(shade,light,.3*sunband+.7*lower);
            float halo = 1.0 - smoothstep(.018,.073+aa,abs(r-pupil_radius-.072));
            float angle = atan(eye.y, eye.x+.00001);
            float petal = .5+.5*cos(13.0*angle+sin(7.0*angle)*.94 + r*2.0);
            float glint = (.33+.67*lower) * halo * detail;
            gem += (dye*.3+vec3(.072,.059,.052)) * glint * (.3+.7*petal);
            gem *= 1.0 + .16 * (petal-.5) * detail;
            // Break up the rim at portrait scale. Fade the small marks at distance.
            float crescent = 1.-smoothstep(.03,.092+aa,abs(r-.736-.041*petal));
            crescent *= smoothstep(.12,.51,eye.y) * (.50+.50*petal) * detail;
            gem += (dye*.20+vec3(.045,.058,.044)) * crescent * (.54+.88*iris_gloss);
            vec3 pupil_paint = vec3(.013,.014,.042)+dye*mix(.03,.19,smoothstep(.07,.56,eye.y));
            vec3 rim_ink = vec3(.011,.009,.023)+dye*vec3(.095,.095,.142);
            base = mix(base, mix(pupil_paint, mix(rim_ink,gem,edge),pupil), .951);
            if (iris_pattern > .25) {
                // A broad, coloured inner disc keeps the motif visible at
                // gameplay scale. Only the fine gold filigree fades with distance.
                bool star = iris_pattern < .75;
                vec2 q = abs(eye) * vec2(1.09,.81);
                float disc = 1. - smoothstep(.48-aa, .65+aa, r);
                base = mix(base, shade + dye * (.09+.22*lower), disc*.76);
                float d = q.x + q.y + (star ? 1.74 * min(q.x, q.y) : 0.);
                float size = star ? .54 : .34;
                float mark = 1. - smoothstep(size-aa*1.6, size+aa*1.6, d);
                vec3 foil = star ? vec3(1., .79, .30) : vec3(.84, .96, 1.);
                float ring = 1.-smoothstep(.009,.023+aa,abs(r-.57));
                float flake = 1.-smoothstep(.16,.205+aa,abs(eye.x)+abs(eye.y-.695)*.84);
                float petals = smoothstep(.24,.65,eye.y) * smoothstep(.32,.81,r+.105*cos(10.*angle));
                base = mix(base, foil, detail*(star ? .65*ring+.82*flake : .42*petals));
                // Cut a small second facet into the top of the jewel. Its
                // centre follows the iris even while the eyes track a target.
                float crown = abs(eye.x) + .70*abs(eye.y + .58);
                float facet = 1.-smoothstep(.097-aa,.157+aa,crown);
                base = mix(base,vec3(1.,.982,.94),facet * detail);
                float inner = 1. - smoothstep(.06, .125+aa, d);
                base = mix(base, mix(foil, star ? vec3(1.) : dye, inner), mark * (.64+.36*detail));
                base += foil * (.16*mark + .23*facet)*detail;
            }
            float peak = max(base.r,max(base.g,base.b));
            float bright = max(peak-.56,0.);
            base *= 1.0 - bright/max(.001,peak)*(1.0 - 1.0/(1.0+2.0*bright));
            float sky = oval(eye,vec2(-.09,-.34),vec2(.65,.15)) * edge;
            float glimmer = (1.0-smoothstep(.015,.055+aa,abs(r-.68))) * smoothstep(.10,.42,eye.x) * smoothstep(.18,.54,-eye.y);
            float spark = 1.-smoothstep(.04,.087+aa,length((eye-vec2(.46,.41))*vec2(.84,1.1)));
            spark += .70*oval(eye,vec2(.59,.285),vec2(.061,.048));
            vec3 pool = mix(vec3(.16,.21,.22),dye,.28)*crescent;
            vec3 glints = vec3(.27,.39,.60)*glimmer + vec3(1.55,1.75,1.85)*spark;
            EMISSION = base*.19 + pool*(.42+iris_gloss*.32)
                     + (vec3(.075,.125,.24)*sky + glints*detail)*iris_gloss;
            float sclera = smoothstep(.98-aa,1.+aa,r);
            vec3 white = mix(vec3(.49,.35,.47),vec3(.98,.94,.93),smoothstep(-.78,.13,eye.y));
            base = mix(base,white,sclera);
            EMISSION = mix(EMISSION,white*.23,sclera);
            float shine = oval(eye,vec2(-.32,-.42),vec2(.155,.17));
            EMISSION += vec3(1.6)*shine*(.45+iris_gloss);
            SPECULAR = .09;
        } else if (hair_material && !hair_clip) {
            if (hair_card) {
                vec3 rest = detail_bind - vec3(0.0, fringe_eye_height, 0.0);
                float variation = clamp(value + fibre_density - 1.29, -0.85, 0.55);
                painted_hair(tint.rgb, rest, 2.0 * UV.x - 1.0, UV.y, variation,
                             hair_sheen, dot(NORMAL, VIEW), base, EMISSION);
            } else {
                if (crown_underlay) base *= vec3(.78, .70, .82);
                EMISSION = base * 0.113;
            }
        } else if (face_material) {
            EMISSION = base * 0.30;
        } else if (cloth_material || coat_panel > 0) {
            float edge = 1.0 - smoothstep(0.0, 0.65, abs(dot(NORMAL, VIEW)));
            if (coat_panel > 0) {
                base = coat_colour(base, detail_bind);
            } else {
                base = original_outfit(base, detail_bind);
            }
            base *= 1.0 - 0.29 * edge;
            EMISSION = base * contact * (coat_panel == 4 ? 0.205 : 0.087);

        }
    }
    if (cloth_material && original_cut >= 0) {
        vec3 fabric = OUTPUT_IS_SRGB ? COLOR.rgb : pow(COLOR.rgb,vec3(2.2));
        base = fabric * mix(vec3(1.),tint.rgb,.42);
        EMISSION = base*.105;
    }
    ALBEDO = base * contact;
    ROUGHNESS = iris_material ? (illustrated ? .42 : .17) : (face_skin ? .64 : (hair_card ? .54 : .88));
}

void light() {
    float incidence = dot(NORMAL, LIGHT);
    float band = face_material ? smoothstep(-0.52, 0.40, incidence)
                               : smoothstep(-0.15, 0.23, incidence);
    if (hair_material && !illustrated) {
        band = .55*smoothstep(-.40,.52,incidence)+.45*smoothstep(-.30,.90,incidence);
        if (outdoor_fabric && LIGHT_IS_DIRECTIONAL) {
            // Keep the underside of pale locks distinct against bright sky fill.
            band = mix(band, band*band*(3.0-2.0*band), .38);
        }
    }
    if (skin_material) {
        band = mix(band, smoothstep(-.55,.84,incidence), .66);
    }
    if (illustrated && face_skin) {
        float cheek_band = smoothstep(-0.40, 0.03, incidence);
        band = .41 + .32 * cheek_band + .09 * smoothstep(-.46,.92,incidence);
    }
    float diffuse = mix(skin_material ? .23 : (face_material ? .19 : .07), .88, band);
    float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
    float rim = pow(1.0 - facing, 3.5) * smoothstep(0.0, 0.65, incidence);
    float gain = direct_light_gain;
    if (outdoor_fabric && cloth_material) {
        float pale = smoothstep(.36,.80,dot(ALBEDO,vec3(.21,.72,.07)));
        diffuse = mix(diffuse, .12 + .70*smoothstep(-.24,.89,incidence),pale);
        rim *= 1.0-.65*pale;
    }
    if (skin_material && LIGHT_IS_DIRECTIONAL) {
        float sun = smoothstep(0.20, 0.82, band * ATTENUATION);
        gain = mix(gain, sunlit_skin_gain, sun);
        if (illustrated && outdoor_fabric) {
            // Leave colour headroom for the sky and warm fill under midday sun.
            // Keep the same light response in shade and under moonlight.
            float bright = smoothstep(0.38, 0.95, dot(LIGHT_COLOR, vec3(.21,.72,.07)) / PI);
            gain *= 1.0 - 0.46 * bright * sun;
        }
    }
    vec3 light_energy = LIGHT_COLOR * ATTENUATION * gain / PI;
    vec3 bounce = mix(vec3(0.91, 0.88, 0.98), vec3(1.0), band);
    if (skin_material) {
        // A warm, wrapped terminator approximates shallow skin scattering in
        // the compatibility renderer. Attenuation still respects scene shadows.
        float warm = (1.0-smoothstep(-.16,.53,incidence))*smoothstep(-.88,-.16,incidence);
        bounce = mix(bounce,vec3(1.10,.91,.83),warm*.64);
        diffuse += warm*.052;
        if (outdoor_fabric && face_skin) {
            // A small warm bounce on the turning cheek keeps the shadow readable.
            bounce += vec3(.038,.013,.007)*warm*(1.0-.5*facing);
        }
    }
    if (hair_material && illustrated) {
        DIFFUSE_LIGHT += light_energy * hair_irradiance(incidence, facing);
    } else if (illustrated && (cloth_material || coat_panel > 0)) {
        DIFFUSE_LIGHT += light_energy * cloth_light(incidence, facing);
    } else {
        DIFFUSE_LIGHT += light_energy * bounce * (diffuse + rim * (hair_material ? 0.23 : 0.10));
    }
    float lit = smoothstep(-0.04, 0.78, incidence);
    if (hair_card && !illustrated) {
        vec3 half_vec = normalize(LIGHT + VIEW + vec3(.0001));
        float along = dot(normalize(lock_axis+vec3(.0001)), half_vec);
        float lobe = pow(max(0.0,1.0-along*along), 16.0);
        float sheen = gloss_mask * (.15+.85*lit) * (.62+.52*lobe) * (.52+.48*facing);
        SPECULAR_LIGHT += light_energy * mix(tint.rgb,vec3(1.0,.96,.90),.46)
                * sheen * mix(.075,.68,hair_sheen);
    } else if (iris_material) {
        vec3 half_vec = normalize(LIGHT+VIEW+vec3(.0001));
        float cornea = pow(max(dot(NORMAL,half_vec),0.0),68.0);
        float strength = illustrated ? mix(.012,.067,iris_gloss) : mix(.075,.35,iris_gloss);
        SPECULAR_LIGHT += light_energy*lit*strength*cornea;
    } else if (hair_clip) {
        float edge = max(dot(NORMAL, normalize(LIGHT+VIEW+vec3(.0001))),0.0);
        SPECULAR_LIGHT += light_energy*pow(edge,22.0)*.25;
    } else if (face_skin) {
        float roll = max(dot(NORMAL,normalize(LIGHT+VIEW+vec3(.0001))),0.0);
        SPECULAR_LIGHT += light_energy*(gloss_mask*pow(roll,18.0)*.34+.042*pow(roll,10.));
    } else if (cloth_material) {
        float roll = max(dot(NORMAL, normalize(LIGHT + VIEW + vec3(0.0001))), 0.0);
        float sheen = gloss_mask * 0.19 * pow(roll, 9.0);
        if (satin_material) sheen += 0.16 * pow(roll, 14.0);
        SPECULAR_LIGHT += light_energy * lit * sheen * (outdoor_fabric ? .60 : 1.0);
    }
}
