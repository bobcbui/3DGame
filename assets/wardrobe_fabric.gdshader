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
uniform bool over_skirt = false;

varying vec3 rest_position;

void vertex() {
    rest_position = vec3(UV, UV2.x);
    VERTEX += NORMAL * cloth_ease(rest_position, design < 6 ? design : 10, vec3(hip, neck, foot));
    if (over_skirt) {
        // The original bell skirt flares from the high waist. Follow its
        // slope in bind space, including the ease around the back panel.
        float flare = 1.0 - smoothstep(0.025, 0.151, UV.y - hip);
        float back = smoothstep(0.0, .067, UV2.x);
        float depth = .32 + back * (.36 + .12 * max(fit_shape.y, 0.0));
        VERTEX.xz += vec2(UV.x, UV2.x) * vec2(design == 1 ? .22 : .16, depth) * flare;
    }
    if (illustrated && design <= 2) {
        // Taper the puffed sleeve into the wrist. Keep the original elbow
        // allowance and the additive fit for large builds.
        float arm = smoothstep(0.15, 0.27, abs(UV.x));
        float elbow = 1.0 - smoothstep(0.0, 0.075, abs(abs(UV.x) - 0.34));
        float cuff = smoothstep(sleeve - 0.064, sleeve - 0.020, abs(UV.x));
        float taper = design == 0 ? .016 : .006;
        float allowance = (design == 1 ? .013 : .004) * elbow;
        VERTEX -= NORMAL * arm * (taper - allowance + 0.007 * cuff);
        // The library's fitted shell has abrupt changes of normal over the
        // front darts. The woven outer panel spans the darts as a single piece.
        float drop = neck - UV.y;
        float front = smoothstep(.034, .086, -UV2.x) * (1.0 - smoothstep(.102, .147, abs(UV.x)));
        float support = smoothstep(.045, .095, drop) * (1.0 - smoothstep(.194, .296, drop));
        float bridge = (1.0 - smoothstep(.0, .079, abs(UV.x))) * support * front;
        VERTEX.x += 0.62 * UV.x * bridge;
        VERTEX.z -= (design == 1 ? .010 : .018) * bridge;
        // Bring the neckline back to the neck at the shoulder seam.
        float neck_edge = (1.0 - smoothstep(.024,.069,drop)) * (1.0 - smoothstep(.046,.096,abs(UV.x)));
        VERTEX -= NORMAL * .006 * neck_edge;
        if (masculine) {
            // The same skinned shell is shared by both templates. Cut the
            // side seam straighter and flatten the darts on the men's fit.
            float waist = 1.0 - smoothstep(.025,.141,abs(UV.y-hip-.126));
            float hem = 1.0 - smoothstep(.015,.090,abs(UV.y-hip));
            float sides = 1.0 - smoothstep(.147,.200,abs(UV.x));
            VERTEX.x += UV.x * sides * (.245 * waist - .034 * hem);
            VERTEX.z += front * (.015 * support - .009 * waist);
        }
        vec3 drape = normalize(vec3(5.1 * VERTEX.x, clamp((.157 - drop) * 5.0, -.18, .45), -1.0));
        NORMAL = normalize(mix(NORMAL, drape, .95 * front * support));
    } else if (illustrated && design >= 6) {
        // Keep the shoe upper clear of the original boot during stride.
        VERTEX += NORMAL * .005 * smoothstep(.024,.057,UV.y);
    }
}

float stripe(float distance_to_center, float width) {
    float edge = max(fwidth(distance_to_center) * .55, .00035);
    return 1.0 - smoothstep(width - edge, width + edge, abs(distance_to_center));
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
    float collar_band = 0.0;
    float hem_y = hip + (over_skirt ? .028 : -.049);
    if (design <= 2) {
        float collar = mix(neck - 0.052 + min(x, 0.073) * 0.47, neck + 0.115, smoothstep(0.065, 0.119, x));
        if (illustrated) {
            collar = neck - .009 + .26*x + .022*smoothstep(.023,.087,x) - .034*smoothstep(-.060,.020,-p.z);
        }
        if (p.y < hem_y || x > sleeve || p.y > collar) discard;
        float cuff = step(sleeve - 0.027, x);
        float ribbing = max(cuff, step(p.y, hem_y + 0.024));
        base *= mix(1.0, 0.72 + 0.07 * fabric_wave(p.x * 65.0 + p.y * 34.0), ribbing);
        collar_band = (1.0 - smoothstep(.015,.019,collar-p.y)) * (1.0 - smoothstep(0.069, 0.096, x));
        base = mix(base, trim.rgb, max(collar_band, cuff * 0.78));
        if (design == 1) {
            roughness = 0.96;
            reflectance = 0.08;
            float knit_axis = mix(p.x, p.y + .36*p.z, smoothstep(.14, .182, x));
            float braid = fabric_wave(104.0 * knit_axis + .12 * fabric_wave(68.0 * p.y));
            base *= 1.0 + braid * 0.024;
            relief += .000095 * braid;
            float binding = stripe(collar - p.y - .012, .0014) * collar_band;
            base *= 1.0 + .33 * binding;
            relief += .00052 * binding;
            float dropped_seam = stripe(x - 0.196 + 0.16 * (neck - p.y), 0.0012);
            base *= 1.0 - 0.085 * dropped_seam * smoothstep(neck - 0.25, neck - 0.13, p.y);
        } else {
            float shoulder = smoothstep(neck - 0.20, neck - 0.035, p.y);
            roughness = mix(0.83, 0.74, shoulder);
            reflectance = mix(0.19, 0.25, shoulder);
            float panel = smoothstep(0.140, 0.158, x);
            base = mix(base, dye.rgb * (design == 0 ? 1.29 : 0.64), panel * (1.0 - cuff) * (1.0 - collar_band));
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
            float cargo = pocket(vec2(x - 0.112, p.y - hip + 0.194 + .23*abs(x-.112)), vec2(0.026, 0.055));
            float inset = 1.0 - smoothstep(-0.003, 0.002, cargo);
            float top_stitch = stripe(p.y - hip + 0.151, 0.003) * inset;
            base = mix(base, dye.rgb * 1.30, inset * 0.68);
            base = mix(base, trim.rgb * 0.64, stripe(cargo, 0.0015) * 0.55 + top_stitch * 0.40);
            float flap = smoothstep(hip-.172,hip-.168,p.y-.17*abs(x-.112)) * (1.0-smoothstep(hip-.152,hip-.146,p.y)) * inset;
            base = mix(base, dye.rgb*0.75, flap);
            float snap = length(vec2(x-0.112,p.y-hip+.157));
            float fastener = 1.0-smoothstep(.003,.005,snap);
            base *= 1.0 - .24*stripe(cargo-.003,.002) - .18*stripe(p.y-hip+.174-.17*abs(x-.112),.002)*inset;
            base = mix(base, vec3(.75,.56,.29),fastener);
            metal = .68*fastener;
            relief += .0012*fastener + .0013*flap + .0011*inset;
        } else {
            float stitch = stripe(x - mix(0.071, 0.135, clamp((p.y - foot) / 0.60, 0.0, 1.0)), 0.0017);
            base = mix(base, trim.rgb * 0.77, stitch * 0.42 * (1.0 - waist) * (1.0 - cuff));
        }
    } else {
        float sole = 1.0 - smoothstep(0.018, 0.026, p.y);
        base = mix(base, trim.rgb * mix(.52, .89, smoothstep(.005, .015, p.y)), sole);
        float welt = stripe(p.y - 0.027, 0.0018);
        base = mix(base, trim.rgb * 1.14, welt * 0.73);
        base *= 1.0 - .21 * stripe(p.y - .032, .0016);
        relief += .0008 * welt;
        float toe = 1.0 - smoothstep(-0.105, -0.065, p.z);
        base = mix(base, dye.rgb * 1.38, toe * (1.0 - sole) * 0.65);
        float crossbar = stripe(p.z + (design == 7 ? 0.061 : 0.046), 0.005);
        float upper = smoothstep(0.035, 0.063, p.y) * step(0.031, x) * step(x, 0.077);
        base = mix(base, trim.rgb, upper * crossbar);
        float facing = smoothstep(0.036, 0.061, p.y) * (1.0 - smoothstep(-0.004, 0.016, p.z));
        float tongue = 1.0 - smoothstep(0.015, 0.031, abs(x - 0.057));
        float leather = max(toe, 0.60 * facing * tongue) * (1.0 - sole);
        roughness = mix(0.78, 0.54, leather);
        reflectance = mix(0.18, 0.37, leather);
        float shoe_v = p.z + 0.070;
        float lace_band = smoothstep(-0.005, 0.003, shoe_v) * (1.0 - smoothstep(0.060, 0.070, shoe_v));
        float lace = min(abs(fract(shoe_v * 42.0 + (x-0.057)*21.0)-0.5),
                         abs(fract(shoe_v * 42.0 - (x-0.057)*21.0)-0.5));
        float cord = facing * tongue * lace_band * (1.0 - smoothstep(0.065, 0.15, lace));
        base *= 1.0 - .21 * facing * tongue * lace_band;
        base = mix(base, mix(trim.rgb, vec3(0.91, 0.84, 0.69), 0.62), cord);
        relief += .0012 * cord;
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
        // Stop the cables where the body panel meets the shoulder yoke.
        float facing = smoothstep(.028,.068,-p.z) * smoothstep(.218,.252,neck-p.y);
        base *= 1.0 + (0.105*cable-0.13*trough)*facing;
        relief += .00062 * cable * facing;
    } else if (design == 2) {
        float arm = step(0.22,x)*step(x,sleeve-0.038);
        float piping = stripe(x-0.29-0.23*(neck-p.y),0.004)
                     + stripe(x-0.309-0.23*(neck-p.y),0.0018);
        base = mix(base, mix(trim.rgb,dye.rgb,0.24),piping*arm*0.82);
        float chest_yoke = p.y-neck+0.112+0.22*x;
        float shoulder = smoothstep(-.001,.002,chest_yoke);
        base = mix(base, dye.rgb*.57, .55*shoulder);
        base *= 1.0 - .26*stripe(chest_yoke, .002) + .15*stripe(chest_yoke+.005, .0012);
        float front = smoothstep(.022,.053,-p.z);
        vec2 uv = p.xy - vec2(.062, neck-.106);
        float badge = pocket(uv,vec2(.020,.012));
        float brass = max(stripe(badge,.0018), stripe(uv.y + .61 * abs(uv.x)-.004,.0022) *
                (1.0 - smoothstep(.011,.014,abs(uv.x)))) * front;
        base = mix(base, dye.rgb * .36, front * (1.0-smoothstep(-.001,.001,badge)));
        base = mix(base, trim.rgb, brass);
        relief += .00086 * brass - .0007 * stripe(chest_yoke,.004);
        metal = .44 * brass;
    } else if (design >= 3 && design <= 5) {
        float leg = clamp((p.y-foot)/max(hip-foot,0.01),0.0,1.0);
        float knee_distance = (leg-.48)*8.0;
        float knee = exp(-knee_distance*knee_distance);
        float front = smoothstep(0.004,0.050,-p.z);
        float crease = fabric_tuck(p.y - foot - .105 - .40*x) + fabric_tuck(p.y - foot - .077 + .25*x);
        base *= 1.0 + .084*crease - .20*smoothstep(.84,.96,leg);
        relief += .0018 * crease;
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
        float yoke = design == 1 ? 0. : stripe(p.y - neck + 0.137 + 0.16*min(x,0.18), 0.0016);
        base = mix(base, trim.rgb, yoke * smoothstep(0.024,0.058,p.z) * 0.48);
    } else if (p.z > 0.026 && design >= 3 && design <= 5) {
        vec2 pocket_uv = vec2(x-0.068, p.y-hip+0.090);
        float edge = pocket(vec2(pocket_uv.x, pocket_uv.y+0.22*abs(pocket_uv.x)), vec2(0.033,0.034));
        float seam = stripe(edge, 0.0015);
        float flap = stripe(pocket_uv.y-0.020+abs(pocket_uv.x)*0.19,0.0013);
        float panel = 1.0 - smoothstep(-.002, .001, edge);
        base *= 1.0 + .09*panel - .23 * stripe(edge-.003,.002);
        base = mix(base, trim.rgb, (seam*0.54+flap*0.33*panel) * (design == 5 ? 0.52 : 1.0));
        relief += .0014 * panel;
    } else if (design >= 6 && p.z > 0.015) {
        float heel = stripe(p.y - 0.051 - 0.18*abs(x-0.058), 0.0024);
        base = mix(base, trim.rgb, heel*0.73);
    }
    if (illustrated && design == 0) {
        // Keep the Victoria colourway's pale yoke and the original mint
        // lower panel. All boundaries are in the standing bind pose.
        vec3 ivory = mix(trim.rgb, vec3(1.0, 0.97, 0.85), 0.62);
        vec3 jade = dye.rgb * vec3(0.39, 0.59, 0.53);
        float front = smoothstep(0.024, 0.060, -p.z);
        float panel = p.y - neck + 0.111 - min(0.028, x * x * 1.38);
        float arm = smoothstep(0.130, 0.177, x);
        float yoke = max(arm, smoothstep(-0.002, 0.002, panel));
        float raglan = stripe(x - 0.056 - 0.64 * (neck - p.y), 0.0015);
        float band = min(p.y - hem_y, sleeve - x);
        float rib = 1.0 - smoothstep(0.029, 0.032, band);
        rib = max(rib, collar_band);
        vec3 pale = mix(dye.rgb, ivory, 0.57);
        base = mix(base, pale, yoke * 0.92);
        base *= 1.0 - 0.22 * raglan * yoke;
        base = mix(base, ivory, stripe(panel - 0.004, 0.0014) * (1.0 - arm));
        base = mix(base, jade, rib);
        float sleeve_band = stripe(x - 0.317, 0.004) + stripe(x - 0.330, 0.0015);
        base = mix(base, ivory, max(sleeve_band, rib * stripe(band - 0.015, 0.003)));
        vec2 badge = p.xy - vec2(0.076, neck - 0.078);
        float mark = stripe(badge.y + abs(badge.x) * 0.85 - 0.007, 0.0022);
        base = mix(base, jade, front * mark * (1.0 - smoothstep(0.012, 0.015, abs(badge.x))));
    }
    if (design <= 2) {
        float band = min(p.y - hip + .049, sleeve - x);
        float rib = 1.0 - smoothstep(.022,.026,band);
        float rib_wave = fabric_wave(98.0 * (x > .28 ? p.y + .32*p.z : p.x + .4*p.z));
        base *= 1.0 + .058 * rib * rib_wave - .19 * stripe(band-.027,.002);
        relief += .00038 * rib * rib_wave - .00072 * stripe(band-.027,.002);
        if (!FRONT_FACING && x > .24) base *= .62;
        // Ease at the waist pulls towards the side seam. Keep the rigid zipper flat.
        float waist = smoothstep(.012,.082,x) * (1.0-smoothstep(.130,.182,x));
        float gather = fabric_tuck(p.y-hip-.077+.49*x) + fabric_tuck(p.y-hip-.044-.39*x);
        base *= 1.0 + .087 * gather * waist;
        relief += .0028 * gather * waist;
        if (design != 1) {
            float front = smoothstep(.025,.056,-p.z);
            float opening = p.y-hip-.062-(x-.071)*.76;
            float ends = front * smoothstep(.050,.056,x) * (1.0-smoothstep(.120,.126,x));
            vec3 facing = design == 0 ? dye.rgb * vec3(.39,.59,.53) : dye.rgb*.53;
            base = mix(base, facing, ends*stripe(opening,.006));
            base *= 1.0 + .37*ends*stripe(opening+.003,.0016) - .32*ends*stripe(opening-.005,.0015);
            relief += .0013*ends*stripe(opening+.002,.003);
            float tape = stripe(p.x,.0065)*front;
            float teeth = stripe(p.x,.0024)*front;
            float link = fabric_wave(p.y*186.0 + .24*sign(p.x));
            vec2 pull_uv = vec2(p.x, p.y-neck+.068);
            float pull = pocket(pull_uv,vec2(.005,.013));
            float tab = (1.0-smoothstep(-.0005,.0015,pull)) * front;
            float eye = 1.0 - smoothstep(.001,.003,length(pull_uv+vec2(0.0,.007)));
            vec3 brass = design == 0 ? vec3(.91,.58,.21) : trim.rgb;
            base = mix(base, facing*.55, tape);
            base = mix(base, brass * (.85 + .32*link), teeth);
            base = mix(base, brass * (1.1-.84*eye+ .41*stripe(pull,.001)), tab);
            metal = max(metal, max(.46*teeth, .61*tab));
            relief += .00066*teeth - .00041*tape + .00155*tab;
        }
    }
    // Large folds survive in play. Twill only resolves at portrait distance.
    if (design < 6) {
        float leg = clamp((p.y-foot)/max(hip-foot,.01),0.0,1.0);
        float joint_distance = design < 3 ? (x-.325)*15.0 : (leg-.46)*9.0;
        float joint = exp(-joint_distance*joint_distance);
        float fold = design<3 ? x*102.0+p.z*42.0+p.y*20.0 : p.y*89.0+x*33.0+p.z*28.0;
        float thread = fabric_wave((p.y+.67*p.x-.31*p.z)*375.0);
        float fold_ridge = joint * (cos(fold) + .48 * cos(1.6*fold - 48.0*p.z));
        relief += .0025*fold_ridge + .00010*thread;
        base *= 1.0 + .016*thread + .070*fold_ridge;
        roughness = clamp(roughness+.035*thread-.045*fold_ridge,.3,1.0);
    }
    NORMAL = fabric_normal(VERTEX, NORMAL, relief * length(MODEL_MATRIX[1].xyz));
    if (illustrated) {
        if (design <= 2) {
            float arm = smoothstep(.140,.21,x);
            float folded = mix(tailored_joints(p, hip, neck, false), tailored_joints(p, hip, neck, true), arm);
            base = cloth_planes(base, .74 * folded);
            float shoulder = x - .062 - (neck - p.y) * (masculine ? .82 : .60);
            float binding = edging(shoulder, .0022) * smoothstep(neck-.186, neck-.107, p.y);
            float sleeve_band = x - sleeve + .070 + .22 * (neck - p.y);
            float cuff = edging(sleeve_band, .003) + .73*edging(sleeve_band + .013,.0018);
            float hem = edging(p.y-hem_y-.013,.0021)*(1.-arm);
            if (design == 1) {
                // A short row of diamonds follows the shoulder seam of the knit.
                float row = p.y-neck+.110-.29*min(.24,x);
                float motif = abs(row) + abs(mod(x,.046)-.023)*.73;
                float band = edging(motif-.013,.0021) * (1.-smoothstep(.086,.095,x));
                base = mix(base,trim.rgb,.68*max(band,.5*edging(row+.021,.002)*(1.-smoothstep(.090,.118,x))));
                base = mix(base,trim.rgb, .82*max(hem,cuff));
            } else {
                float front = smoothstep(.02,.052,-p.z);
                float side = x - .136 + (masculine ? .009 : .036) * (neck-p.y);
                float piping = edging(side,.0023) * (1.-arm) * smoothstep(.112,.206,neck-p.y)
                           * smoothstep(hip-.026,hip-.012,p.y);
                float pocket_welt = edging(p.y-hip-.062-(x-.071)*.76-.009,.0019) * front
                                * smoothstep(.046,.061,x) * (1.-smoothstep(.116,.127,x));
                vec3 thread = design == 0 ? dye.rgb*vec3(.43,.72,.72) : trim.rgb;
                base *= 1. - .24 * smoothstep(.001,.009,side) * (1.-arm);
                base = mix(base,thread,.82*max(pocket_welt,max(binding,cuff)));
                base = mix(base,trim.rgb,.55*max(hem,piping));
            }
        } else if (design <= 5) {
            float leg = (p.y - foot) / (hip - foot);
            float knee = p.y - mix(foot,hip,.49);
            float crease = pressed_fold(knee-.49*(x-.06)-.022,.024)
                       + .72*pressed_fold(knee+.35*(x-.08)+.042,.019);
            float side = x - mix(.082,.153,smoothstep(.12,.9,leg));
            float edge = edging(side,.0023) + .68*edging(side+.009,.0016);
            base = cloth_planes(base,.66*crease);
            base *= 1. - .21*smoothstep(-.006,.011,side);
            if (design != 5) base = mix(base, trim.rgb, .46*edge);
        } else {
            float ankle = edging(p.y-.081+.27*abs(x-.062),.003);
            base = mix(base,trim.rgb,.86*ankle*smoothstep(-.074,-.019,p.z));
        }
        float rim = 1.0 - smoothstep(0.0, .57, abs(dot(NORMAL, VIEW)));
        base = fabric_pigment(base, metal, outdoor_fabric) * (1.0 - rim*.16);
        EMISSION = base * (.072 + .22 * metal);
    } else if (outdoor_fabric) {
        float pale = smoothstep(.36,.90,dot(base,vec3(.21,.72,.07)));
        base *= 1.0-.12*pale;
        reflectance *= 1.0-.55*pale;
        roughness = mix(roughness,.94,.65*pale);
    }
    ALBEDO = base;
    METALLIC = metal;
    ROUGHNESS = mix(roughness,.38,metal);
    SPECULAR = reflectance;
}

void light() {
    fitted_lighting(NORMAL, VIEW, LIGHT, LIGHT_COLOR * ATTENUATION / PI,
                    METALLIC, ROUGHNESS, illustrated, DIFFUSE_LIGHT, SPECULAR_LIGHT);
}
