shader_type spatial;
render_mode specular_disabled;

uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 shadow_tint : source_color = vec4(0.67, 0.65, 0.79, 1.0);
uniform float face_softness : hint_range(0.0, 1.0) = 0.0;
uniform float graphic_highlight : hint_range(0.0, 0.15) = 0.0;
uniform bool jacket_panel = false;
uniform vec4 panel_tint : source_color = vec4(1.0);
uniform bool garment_hem = false;
uniform vec4 hem_tint : source_color = vec4(1.0);
varying vec3 painted_colour;
varying vec3 authored_position;

vec3 to_linear(vec3 value) {
    return mix(value / 12.92, pow((value + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), value));
}

void vertex() {
    painted_colour = OUTPUT_IS_SRGB ? COLOR.rgb : to_linear(COLOR.rgb);
    authored_position = VERTEX;
}

void fragment() {
    ALBEDO = painted_colour * tint.rgb;
    if (jacket_panel) {
        float seam = 1.205 - abs(authored_position.x) * 0.12;
        float feather = max(fwidth(authored_position.y) * 0.7, 0.0005);
        float panel = 1.0 - smoothstep(seam - feather, seam + feather, authored_position.y);
        ALBEDO = painted_colour * mix(tint.rgb, panel_tint.rgb, panel);
    }
    if (garment_hem) {
        float band = smoothstep(0.916, 0.920, authored_position.y) * (1.0 - smoothstep(0.949, 0.953, authored_position.y));
        ALBEDO = mix(ALBEDO, painted_colour * hem_tint.rgb, band);
    }
    ROUGHNESS = 1.0;
    SPECULAR = 0.0;
}

void light() {
    float facing = dot(NORMAL, LIGHT);
    float feather = mix(0.025, 0.09, face_softness);
    float lit = smoothstep(0.10 - feather, 0.10 + feather, facing);
    float upper = smoothstep(0.64 - feather, 0.64 + feather, facing);
    vec3 shade = mix(shadow_tint.rgb, vec3(0.91), lit);
    shade = mix(shade, vec3(1.0), upper * 0.42);
    // Broad painted accents replace a physically glossy specular lobe.
    float accent = smoothstep(0.86, 0.91, dot(reflect(-LIGHT, NORMAL), VIEW));
    DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * ATTENUATION * (shade + graphic_highlight * accent) * 0.62;
}
