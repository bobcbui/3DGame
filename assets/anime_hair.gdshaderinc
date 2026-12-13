// The original long cuts are skinned to the head. Keep bangs and temples
// free, then arc the back over the carry handle before releasing the tips.
void drape_over_pack(inout vec3 p, vec3 rest, float eye, float skinned_z) {
    float drop = eye - rest.y;
    float back = smoothstep(0.006, 0.094, rest.z);
    float around = smoothstep(-0.030, 0.252, drop);
    // The pack rotates forward with the chest during a run. The skinned
    // displacement gives us the lean without uploading another bone matrix.
    float lean = clamp(rest.z - skinned_z, 0.0, 0.095);
    float rise = 0.098 * smoothstep(-0.064, 0.288, drop);
    float reach = 0.152 + 0.67 * (0.155 - rest.z) + 0.25 * lean;
    p.z += back * reach * around;
    p.y += back * (rise + 0.565 * lean * smoothstep(-0.047, 0.259, drop));
    p.x += rest.x * (0.27 * around * (1.0 - back) * smoothstep(-0.024, 0.020, rest.z));
}

// The three base cuts and generated curves use the same eye-relative
// coordinates. Large colour shapes cross UV seams, smaller accents follow
// the bend of each individual lock. All widths below are in bind metres.
void painted_hair(vec3 dye, vec3 p, float across, float along, float variation,
                  float sheen, float facing, out vec3 pigment, out vec3 sheen_light) {
    float value = dot(dye, vec3(.24,.66,.10));
    float dark = 1. - smoothstep(.15,.61,OUTPUT_IS_SRGB ? value : sqrt(value));
    float lit = clamp(abs(facing),0.,1.);
    float contour = 1. - smoothstep(.02,.56,lit);
    float arch = p.y + min(.022, 1.58*p.x*p.x);
    float temple = smoothstep(.055,.113,abs(p.x));
    float phase = dot(p.xz,vec2(65.,41.));
    float detail = 1. - smoothstep(.045,.28,fwidth(across));
    float wave = across*5.7 + sin(phase + along*3.6);
    float sweep = .5+.5*sin(wave);
    float slash = .5+.5*cos(wave*2.23+.89*sin(wave));
    float clump = detail * (.045*sweep + .02*slash);
    // A cool shadow between locks, a warm lit face and a second, cooler
    // value at the ends. Keep dark hair legible against the collar.
    float root = smoothstep(.087,.161,arch);
    float tip = smoothstep(.69,1.,along);
    float edge = max(.0016,.76*fwidth(arch));
    float shadow = 1.-smoothstep(-.014,.058,arch+.021*sin(phase));
    vec3 under = mix(vec3(.77,.66,.66),vec3(.83,.81,.96),dark);
    vec3 middle = mix(vec3(1.01,.95,.87),vec3(1.,.995,1.08),dark);
    vec3 base = mix(middle,under,.68*shadow+.89*root);
    float cavity = mix(.125,.218,dark)*clamp(variation,-.58,.56);
    float rim = 1.-smoothstep(.0,.29,lit);
    pigment = dye*base*(.96+cavity+clump+.11*tip-.21*contour-.15*rim);
    // Broken satin ribbon. Filter the shape at gameplay distance so it
    // becomes a soft reflection before the faceted trim drops below 1 px.
    float facet = smoothstep(.21,.77, .5+.5*cos(wave*.96+phase*.37));
    // Align the broad reflection across overlapping cards in head space.
    // Only the smaller brush strokes depend on the UV direction of a lock.
    float height = arch - .095 + .0054*sin(p.x*56. + 1.04) + .008*temple;
    height += detail*(.0035*sweep + .001*slash);
    float thickness = .004 + .005*mix(.46,facet,detail);
    float ribbon = 1.-smoothstep(thickness-edge,thickness+edge,abs(height));
    float gleam = 1.-smoothstep(0.,.003+edge,abs(height-.0016));
    float washed = 1.-smoothstep(.003,.033,abs(height));
    float reflection = washed*.19 + ribbon*(.22 + .27*detail*facet) + gleam*.27*detail*facet;
    reflection *= mix(1.27, 1.13, dark);
    float second = p.y+.128+.032*sin(phase*.36)+detail*.007*sweep;
    reflection += (1.-smoothstep(.002,.055,abs(second)))*(.17+.36*detail*facet);
    reflection += .17*smoothstep(.12,.31,-p.y)+.12*tip;
    vec3 glaze = mix(dye,mix(vec3(1.,.84,.58),vec3(.65,.63,.92),dark),.55);
    float glow = sheen*(.11*contour+reflection*(.43+.57*lit));
    sheen_light = pigment*.08 + glaze*glow*mix(.61,1.14,dark)*(OUTPUT_IS_SRGB ? 1. : .52);
    sheen_light += vec3(.029,.025,.038)*dark*(OUTPUT_IS_SRGB ? 1. : .15);
}

vec3 hair_irradiance(float incidence, float facing) {
    float band = .53*smoothstep(-.22,.14,incidence)+.47*smoothstep(.02,.78,incidence);
    float rim = pow(1.0-facing,3.5)*smoothstep(.02,.64,incidence);
    return mix(vec3(.102,.079,.171),vec3(.864,.834,.799),band)+rim*.088;
}
