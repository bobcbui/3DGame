shader_type spatial;
render_mode cull_disabled, specular_disabled;

uniform bool sprigs = false;
varying vec3 crown;
varying vec3 sky_normal;
varying float variation;

float hash(vec2 cell) {
    vec3 q = fract(cell.xyx * vec3(.1031, .1030, .0973));
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}

float dapple(vec2 p) {
    vec2 cell = floor(p);
    vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
    return mix(mix(hash(cell), hash(cell + vec2(1,0)), f.x),
               mix(hash(cell + vec2(0,1)), hash(cell + vec2(1,1)), f.x), f.y);
}

void vertex() {
    crown = VERTEX;
    sky_normal = MODELVIEW_NORMAL_MATRIX * NORMAL;
    vec3 world = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
    variation = 0.5 + 0.5 * sin(dot(MODEL_MATRIX[3].xz, vec2(7.81,4.66)));
    float wave = sin(world.x * 1.35 + world.z * 0.77 + TIME * 1.32);
    float flutter = sin(dot(world, vec3(-3.31,5.25,2.04)) + TIME*2.62);
    float tip = sprigs ? UV.y : 0.0;
    VERTEX.xz += vec2(0.79, 0.61) * (0.038 * wave + tip * (0.038 * wave + 0.033 * flutter));
    float clump = dapple((crown.xz + crown.y * vec2(.73,-.59)) * 2.3 + variation * 21.0);
    VERTEX += NORMAL * (.18 * (clump - .5));
}

float leaf(vec2 p, vec2 a, vec2 b, float width) {
    vec2 d = b-a;
    float t = clamp(dot(p-a,d) / dot(d,d),0.0,1.0);
    return length(p-a-d*t) - 4.0*width*t*(1.0-t);
}

void fragment() {
    if (sprigs) {
        float silhouette = leaf(UV,vec2(.50,.02),vec2(.56,1.0),.10);
        silhouette = min(silhouette,leaf(UV,vec2(.48,.25),vec2(.98,.64),.11));
        silhouette = min(silhouette,leaf(UV,vec2(.56,.28),vec2(.17,.83),.115));
        silhouette = min(silhouette,leaf(UV,vec2(.52,.03),vec2(.01,.41),.12));
        silhouette = min(silhouette,leaf(UV,vec2(.49,.02),vec2(.95,.24),.10));
        if (silhouette > 0.0) discard;
    }
    NORMAL = normalize(sky_normal);
    float slope = (INV_VIEW_MATRIX * vec4(NORMAL,0.0)).y;
    float sunny = smoothstep(2.2,5.24,crown.y) * .66 + slope*.23;
    // The paint follows the branches as they sway. Different projections
    // for broad shade and small flecks prevent regularly spaced light dots.
    vec3 p = crown + variation * vec3(9.3,4.2,13.5);
    float bough = dapple((p.xz + p.y * vec2(.76,-.92)) * 1.76);
    float fleck = dapple((p.zy + p.x * vec2(.68,.71)) * 6.3 + bough * 2.4);
    float tips = dapple((p.xy + p.z * vec2(-.54,.76)) * 14.3 + fleck);
    sunny += .24*(bough-.5) + .18*(fleck-.5) + .11*variation + (sprigs ? .18*UV.y : 0.0);
    vec3 shadow = vec3(.075,.253,.231);
    vec3 green = mix(vec3(.105,.423,.313),vec3(.260,.561,.235),variation);
    vec3 sun = mix(vec3(.30,.667,.423),vec3(.55,.735,.283),variation);
    vec3 paint = mix(shadow,green,smoothstep(-.15,.43,sunny));
    paint = mix(paint,sun,smoothstep(.32,1.03,sunny));
    paint *= .962 + .094 * smoothstep(.52,.68,tips*.62 + fleck*.38);
    ALBEDO = OUTPUT_IS_SRGB ? paint : pow(paint,vec3(2.2));
    EMISSION = ALBEDO * .053;
    ROUGHNESS = 1.0;
}

void light() {
    float facing = dot(NORMAL,LIGHT);
    float band = .4 * smoothstep(-.48,.13,facing) + .6 * smoothstep(-.13,.65,facing);
    DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * mix(vec3(.17,.29,.37),vec3(.72,.79,.72),band) / PI;
}
