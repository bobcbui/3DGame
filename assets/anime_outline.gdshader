shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
uniform float width = 0.00065;
uniform vec4 outline_color : source_color = vec4(0.13, 0.12, 0.19, 1.0);
uniform sampler2D albedo_tex : hint_default_white, filter_linear_mipmap;
uniform bool wardrobe_hidden = false;
void vertex() { VERTEX += NORMAL * width; }
void fragment() {
    if (wardrobe_hidden) discard;
    if (texture(albedo_tex, UV).a < 0.35) discard;
    ALBEDO = outline_color.rgb;
}
