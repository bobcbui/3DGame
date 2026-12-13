shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
#include "res://assets/garment_fit.gdshaderinc"

uniform float width = 0.00065;
uniform vec4 outline_color : source_color = vec4(0.13, 0.12, 0.19, 1.0);
uniform float portrait_ink_mix = 0.0;
uniform sampler2D albedo_tex : hint_default_white, filter_linear_mipmap;
uniform bool wardrobe_hidden = false;
void vertex() {
    if (original_cut >= 0) VERTEX += NORMAL * cloth_ease(CUSTOM0.xyz, original_cut, fit_landmarks);
    VERTEX += NORMAL * width;
}
void fragment() {
    if (wardrobe_hidden) discard;
    if (texture(albedo_tex, UV).a < 0.35) discard;
    ALBEDO = outline_color.rgb;
    if (portrait_ink_mix > 0.0) {
        // Use softer ink at the nose in profile without losing the jawline.
        vec2 bridge = (UV - vec2(.50,.646)) / vec2(.050,.085);
        float softness = 1.0 - smoothstep(.65, 1.0, length(bridge));
        vec3 warm_ink = OUTPUT_IS_SRGB ? vec3(.83,.51,.43) : vec3(.656,.223,.155);
        ALBEDO = mix(outline_color.rgb, warm_ink, portrait_ink_mix * softness);
    }
}
