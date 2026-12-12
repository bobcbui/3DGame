shader_type spatial;
render_mode specular_disabled;

uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 shadow_tint : source_color = vec4(0.67, 0.65, 0.79, 1.0);
uniform float face_softness : hint_range(0.0, 1.0) = 0.0;
uniform float graphic_highlight : hint_range(0.0, 0.15) = 0.0;
uniform bool strand_material = false;
uniform bool jacket_panel = false;
uniform vec4 panel_tint : source_color = vec4(1.0);
uniform float panel_height = 1.205;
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
        float seam = panel_height - abs(authored_position.x) * 0.12;
        float feather = max(fwidth(authored_position.y) * 0.7, 0.0005);
        float panel = 1.0 - smoothstep(seam - feather, seam + feather, authored_position.y);
        ALBEDO = painted_colour * mix(tint.rgb, panel_tint.rgb, panel);
    }
    if (garment_hem) {
        float band = smoothstep(0.916, 0.920, authored_position.y) * (1.0 - smoothstep(0.949, 0.953, authored_position.y));
        ALBEDO = mix(ALBEDO, painted_colour * hem_tint.rgb, band);
    }
    if (strand_material) {
        float root_shade = mix(0.81, 1.0, smoothstep(0.0, 0.22, UV.y));
        float painted_band = exp(-pow((UV.y - 0.43) / 0.13, 2.0));
        ALBEDO *= root_shade;
        vec3 band_colour = mix(tint.rgb, vec3(0.68, 0.61, 0.52), 0.12);
        ALBEDO = mix(ALBEDO, band_colour, painted_band * 0.28);
    }
    ROUGHNESS = 1.0;
    SPECULAR = 0.0;
}

void light() {
    float facing = dot(NORMAL, LIGHT);
    float lit = mix(smoothstep(-0.16,0.30,facing),smoothstep(-0.52,0.72,facing),face_softness);
    if (strand_material) {
        lit = 0.55 * smoothstep(-0.40,0.52,facing) + 0.45 * smoothstep(-0.30,0.90,facing);
    }
    float upper = smoothstep(0.48,0.90,facing);
    vec3 shade = mix(shadow_tint.rgb * 0.35, vec3(0.80), lit);
    shade = mix(shade, vec3(1.0), upper * 0.55);
    // Broad painted accents replace a physically glossy specular lobe.
    float accent = smoothstep(0.86, 0.91, dot(reflect(-LIGHT, NORMAL), VIEW));
    // Godot applies ALBEDO to accumulated irradiance. LIGHT_COLOR includes PI;
    // multiplying by albedo again or omitting PI destroys material contrast.
    DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (shade + graphic_highlight * accent) * (0.85 / PI);
}
