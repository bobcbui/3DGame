// Signed features are evaluated on the continuous head in its own coordinates.
// The same almond boundary clips iris, sclera and glints throughout a blink.
uniform bool portrait = false;
uniform bool masculine = false;
uniform vec4 eyes;    // spacing, height, half width, upper lid height
uniform vec4 lashes;  // tilt, lower lid ratio, pupil size, gloss
uniform vec4 brows;   // rise, arch, thickness, slope
uniform vec4 mouth;   // width, height, smile, fullness
uniform vec4 makeup;  // lip colour strength, blush, freckles, nose height
uniform vec4 iris_tint : source_color;
uniform vec4 lip_tint : source_color;
uniform vec4 brow_tint : source_color;
uniform float blink = 0.0;
varying vec3 head_point;

float ink(float distance_field, float pixel) {
    return 1.0 - smoothstep(-pixel, pixel, distance_field);
}

float soft_spot(vec2 p, vec2 center, vec2 radius) {
    vec2 d = (p - center) / radius;
    return exp(-dot(d, d));
}

vec3 iris_colour(vec2 p, float pixel) {
    float r = length(p);
    float light = 1.0 - smoothstep(-0.78, 0.65, p.y);
    vec3 deep = iris_tint.rgb * vec3(0.20, 0.23, 0.31);
    vec3 colour = mix(deep, iris_tint.rgb, light);
    float crescent = soft_spot(p, vec2(0.02, -0.64), vec2(0.65, 0.29));
    colour += (iris_tint.rgb * 0.31 + vec3(0.025, 0.09, 0.11)) * crescent;
    colour = mix(colour, deep * 0.73, smoothstep(0.78, 1.0, r));
    float pupil = length((p - vec2(0.0, 0.12)) * vec2(1.15, 0.90)) - (0.35 + 0.22 * lashes.z);
    colour = mix(colour, deep * 0.53, ink(pupil, pixel + 0.043));
    float glint = ink(length((p - vec2(0.50, 0.34)) * vec2(1.0, 0.90)) - 0.203, pixel);
    float bounce = ink(length(p - vec2(-0.38, -0.56)) - 0.115, pixel);
    return mix(colour, vec3(1.0, 0.985, 0.97), (glint + 0.61 * bounce) * (0.68 + 0.32 * lashes.w));
}

vec3 paint_eyes(vec3 skin, vec2 p, float pixel, float side) {
    vec2 local = p - eyes.xy;
    vec2 axis = vec2(cos(lashes.x), sin(lashes.x));
    vec2 q = vec2(dot(local, axis), dot(local, vec2(-axis.y, axis.x)));
    float u = q.x / eyes.z;
    float arc = max(0.0, 1.0 - u * u);
    float upper = eyes.w * pow(arc, 0.66);
    float lower = -eyes.w * lashes.y * pow(arc, 0.48);
    float closed = -eyes.w * 0.31 * arc;
    float top = mix(upper, closed, blink);
    float bottom = mix(lower, closed, blink);
    float aperture = max(abs(q.x) - eyes.z, max(q.y - top, bottom - q.y));
    float inside = ink(aperture, pixel) * (1.0 - smoothstep(0.93, 1.0, blink));
    vec3 liner = mix(vec3(0.095, 0.046, 0.055), brow_tint.rgb, 0.13);
    float eye_shade = soft_spot(q, vec2(0.0, eyes.w * 0.64), vec2(eyes.z * 1.09, eyes.w * 0.91));
    skin *= 1.0 - vec3(0.19, 0.28, 0.28) * eye_shade;
    vec3 white = mix(vec3(0.70, 0.63, 0.67), vec3(1.0, 0.978, 0.965),
        smoothstep(0.0, 0.016, top - q.y));
    vec2 radius = vec2(eyes.z * (masculine ? 0.56 : 0.63), eyes.w * (masculine ? 1.15 : 1.06));
    vec2 iris = (q - vec2(-eyes.z * 0.06, eyes.w * 0.095)) / radius;
    iris.x *= side;
    float aa = pixel / radius.x;
    vec3 eye = mix(white, iris_colour(iris, aa), ink(length(iris) - 1.0, aa));
    skin = mix(skin, eye, inside);
    float crease = max(abs(q.y - upper - 0.009) - 0.00065, abs(q.x) - eyes.z * 0.76);
    skin = mix(skin, liner, ink(crease, pixel) * 0.31 * (1.0 - blink));
    float lid = max(abs(q.y - top - 0.0007) - (0.0011 + 0.00205 * arc + 0.0011 * u), abs(q.x) - eyes.z);
    float tail = clamp((u - 0.80) / 0.51, 0.0, 1.0);
    float wing_height = mix(max(upper, 0.006), closed, blink) + 0.003 * tail;
    float wing = max(abs(q.y - wing_height) - 0.0027 * (1.0 - tail), abs(q.x - eyes.z * 1.055) - eyes.z * 0.255);
    float stroke = ink(masculine ? lid : min(lid, wing), pixel);
    stroke = max(stroke, ink(lid - 0.0015, pixel + 0.0020) * 0.62);
    float waterline = max(abs(q.y - bottom) - 0.00066, abs(q.x) - eyes.z);
    skin = mix(skin, liner, max(stroke, ink(waterline, pixel) * (0.27 + 0.27 * u)));
    float t = clamp((local.x + 0.034) / 0.071, 0.0, 1.0);
    float height = brows.x + sin(t * PI) * brows.y + (t - 0.5) * brows.w;
    float thickness = brows.z * (0.45 + 0.79 * sin(PI * pow(t, 0.57))) * (1.0 - 0.52 * t);
    float eyebrow = max(abs(local.y - height) - thickness, abs(local.x - 0.0015) - 0.0355);
    return mix(skin, brow_tint.rgb, ink(eyebrow, pixel));
}

vec3 paint_portrait(vec3 skin, vec3 point) {
    vec2 p = vec2(abs(point.x), point.y);
    float pixel = clamp(max(fwidth(point.x), fwidth(point.y)) * 0.67, 0.00025, 0.007);
    float front = 1.0 - smoothstep(-0.065, -0.026, point.z);
    float cheek = soft_spot(p, vec2(eyes.x + 0.021, eyes.y - 0.043), vec2(0.047, 0.030));
    float nose = soft_spot(p, vec2(0.0, makeup.w), vec2(0.015, 0.016));
    float fringe = smoothstep(0.122, 0.221, p.y);
    float edge = smoothstep(0.064, 0.141, p.x);
    skin *= 1.0 - vec3(0.09, 0.14, 0.15) * edge;
    vec3 face = skin * (1.0 - vec3(0.12,0.17,0.18) * fringe);
    face *= 1.0 - vec3(0.06, 0.35, 0.27) * (cheek * makeup.y + 0.13 * nose);
    float freckles = pow(max(0.0, sin(point.x * 744.0) * cos(p.y * 678.0)), 9.0);
    face *= 1.0 - freckles * makeup.z * cheek * 0.45 * (1.0 - smoothstep(0.001, 0.003, pixel));
    face = paint_eyes(face, p, pixel, sign(point.x));
    float x = p.x / mouth.x;
    float line_y = mouth.y + x * x * mouth.z;
    float seam = max(abs(p.y - line_y) - mouth.w, p.x - mouth.x);
    float corner = length(p - vec2(mouth.x, mouth.y + mouth.z)) - 0.00165;
    float lip = soft_spot(p, vec2(0.0, mouth.y - 0.001), vec2(mouth.x * 0.91, 0.0058));
    face = mix(face, lip_tint.rgb, lip * (0.21 + makeup.x * 0.64));
    face = mix(face, lip_tint.rgb * vec3(0.67,0.43,0.44), ink(min(seam, corner), pixel + 0.0006) * 0.90);
    float accent = soft_spot(p, vec2(mouth.x, mouth.y + mouth.z), vec2(0.0036, 0.004));
    face = mix(face, lip_tint.rgb * 0.84, 0.43 * accent);
    float bottom_glint = soft_spot(p, vec2(0.0, mouth.y - 0.005), vec2(0.005, 0.0016));
    face = mix(face, vec3(1.0), bottom_glint * 0.57);
    return mix(skin, face, front);
}
