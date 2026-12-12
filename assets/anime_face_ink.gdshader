shader_type spatial;
render_mode cull_disabled, specular_disabled, depth_draw_never;

// Eyelashes, eyebrows and catchlights are painted on transparent overlay meshes.
uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0);
uniform float ink_opacity : hint_range(0.0, 1.0) = 1.0;
uniform bool catchlight = false;
uniform float direct_light_gain = 1.0;

void fragment() {
    vec4 ink = texture(albedo_tex, UV);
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
