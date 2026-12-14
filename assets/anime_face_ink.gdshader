shader_type spatial;
render_mode cull_disabled, specular_disabled, depth_draw_never;

// Eyelashes, eyebrows and catchlights are painted on transparent overlay meshes.
uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0);
uniform float ink_opacity : hint_range(0.0, 1.0) = 1.0;
uniform bool catchlight = false;
uniform bool lid_ink = false;
uniform bool lash_ink = false;
uniform float sweep = 0.0;
uniform float lid_weight = 0.0;

// The two UV islands run from tear duct to temple. These tapered strokes
// follow the lid mesh through the blink, wide-eye and gaze poses.
float taper(vec2 point, vec2 root, vec2 tip, float radius, float aa) {
    vec2 ray = tip - root;
    vec2 v = point - root;
    float t = clamp(dot(v, ray) / dot(ray, ray), 0., 1.);
    float d = length(v - t * ray) - radius * (1. - t);
    return 1. - smoothstep(-aa, aa, d);
}

float wing(vec2 p, float aa) {
    float bend = mix(.18, .08, sweep);
    float w = mix(.074, .10, lid_weight);
    float stroke = taper(p, vec2(.64,.344), vec2(.844,bend), w, aa);
    stroke = max(stroke, taper(p, vec2(.534,.318), vec2(.652,.135), .058, aa));
    stroke = max(stroke, taper(p, vec2(.736,.407), vec2(.89,.35), .051, aa) * lid_weight);
    return stroke;
}
// The lower strip begins at v=.48 on both rigs. Its own edge vertices
// move with the lid, including the outer corner during a full blink.
float waterline(vec2 p, float aa) {
    float length_mask = smoothstep(.09,.38,p.x) * (1.-smoothstep(.69,.76,p.x));
    float edge = 1. - smoothstep(.026-aa,.037+aa,abs(p.y-.54));
    float lash = taper(p,vec2(.465,.52),vec2(.456,.676),.03,aa);
    lash = max(lash,taper(p,vec2(.56,.51),vec2(.56,.66),.03,aa));
    lash = max(lash,taper(p,vec2(.642,.513),vec2(.674,.633),.025,aa));
    return max(length_mask*edge, lash*(.74+.26*lid_weight));
}

float fold(vec2 p, float aa) {
    float offset = p.x - .335;
    float edge = .169 + 1.24 * offset * offset;
    float line = 1.-smoothstep(.006-aa,.016+aa,abs(p.y-edge));
    return line*(1.-smoothstep(.107,.244,abs(offset)));
}
uniform float direct_light_gain = 1.0;

void fragment() {
    vec2 source_uv = UV;
    if (catchlight) {
        // Keep the authored highlight on its own eye bone and settle it inward.
        float half_atlas = UV.x < .5 ? 0.0 : .5;
        source_uv = vec2(half_atlas+.159,.438) + (UV - vec2(half_atlas+.183,.425)) * vec2(1.27,1.31);
    }
    vec4 ink = texture(albedo_tex,source_uv);
    if (catchlight) {
        ink.rgb = mix(ink.rgb,vec3(.92,.974,1.),.65);
        vec2 q = vec2(mod(UV.x,.5)-.183, UV.y-.425);
        float diamond = abs(q.x)*2.1 + abs(q.y)*.75;
        float aa = clamp(fwidth(diamond),.002,.023);
        ink.a = mix(ink.a, 1.-smoothstep(.033-aa,.033+aa,diamond),.85);
        ink.a *= 1.0-smoothstep(.231,.250,mod(UV.x,.5));
    }
    if (lid_ink || lash_ink) {
        vec2 p = vec2(abs(UV.x-.5)*2.,UV.y);
        float aa = clamp(length(fwidth(p))*.43,.002,.09);
        float fade = 1.-smoothstep(.022,.075,aa);
        if (lid_ink) {
            float solid = smoothstep(.16,.61,ink.a);
            float contour = max(solid,wing(p,aa));
            contour = max(contour,.87*waterline(p,aa));
            contour = max(contour,.39*fold(p,aa));
            ink.a = mix(ink.a,contour,fade);
        } else {
            ink.a *= .16 + .52*lid_weight;
        }
        // Black plum along the waterline, warm reflected colour at the tips.
        vec3 brown = mix(vec3(.23,.107,.108), vec3(.10,.048,.09),smoothstep(.14,.46,p.y));
        brown = mix(brown, vec3(.32,.112,.133),smoothstep(.46,.55,p.y));
        ink.rgb = OUTPUT_IS_SRGB ? brown : pow(brown, vec3(2.2));
        // The generated fold and inner waterline carry their own soft ends.
        ink.a *= COLOR.a;
        if (lid_ink && UV.y > .65) {
            ink.rgb = vec3(1.0, .61, .48);
        }
    }
    ALBEDO = ink.rgb * tint.rgb;
    if (catchlight) {
        EMISSION = ALBEDO * 0.52;
    }
    ALPHA = ink.a * ink_opacity;
    ROUGHNESS = 1.0;
}

void light() {
    float soft_light = smoothstep(-0.52, 0.40, dot(NORMAL, LIGHT));
    DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * direct_light_gain * mix(0.19, 0.88, soft_light) / PI;
}
