shader_type spatial;
render_mode cull_disabled, specular_disabled, depth_draw_never;

// Eyelashes, eyebrows and catchlights are painted on transparent overlay meshes.
uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0);
uniform float ink_opacity : hint_range(0.0, 1.0) = 1.0;
uniform bool catchlight = false;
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
        ink.a *= 1.0-smoothstep(.231,.250,mod(UV.x,.5));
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
