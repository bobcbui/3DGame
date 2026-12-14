shader_type spatial;
render_mode specular_disabled;

#include "res://games/princess/island/grove_view.gdshaderinc"
uniform bool bark = false;
varying vec3 p;
varying float tilt;
varying float variation;

float hash(vec2 q) {
    vec3 a = fract(q.xyx * vec3(.1031,.1030,.0973));
    a += dot(a, a.yzx + 33.33);
    return fract((a.x+a.y)*a.z);
}

float grain(vec2 q) {
    vec2 f = fract(q);
    f = f*f*(3.0-2.0*f);
    vec2 i = floor(q);
    return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),
               mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}

void vertex() {
    p = VERTEX;
    tilt = NORMAL.y;
    variation = hash(MODEL_MATRIX[3].xz);
}

void fragment() {
    vec3 paint;
    if (bark) {
        if (grove_hides(VERTEX,FRAGCOORD.xy)) discard;
        float a = atan(p.x + 0.0001,p.z);
        vec2 q = vec2(14.0*a + p.y*1.7, p.y*3.0);
        float fibres = grain(q + grain(q*.22)*3.3);
        float ridge = smoothstep(.42,.71,fibres);
        float top = smoothstep(1.31,2.88,p.y);
        paint = mix(vec3(.235,.174,.164),vec3(.425,.345,.264),.29 + ridge*.42 + .22*grain(q*2.7));
        float foot = 1.0 - smoothstep(.03,.28,p.y - .30*grain(q*.28));
        paint = mix(paint,vec3(.174,.273,.15),.75*foot);
        paint *= 1.0 - .33*top;
    } else {
        vec2 uv = p.xz + p.y * vec2(.57,.92) + variation * 19.6;
        float bed = grain(uv*2.6);
        float chips = grain(uv*8.0 + bed*1.8);
        float face = smoothstep(-.08,.87,tilt + (chips-.5)*.37);
        paint = mix(vec3(.332,.417,.515),vec3(.627,.629,.607),face);
        paint *= .86 + .15*bed + .085*chips + .08*smoothstep(.41,.52,chips);
        float crack = p.y + .19*p.z - (.17 + variation*.26)*p.x + .05*chips - .24;
        float fissure = (1.0-smoothstep(.002,.012,abs(crack))) * smoothstep(.39,.69,bed);
        paint *= 1.0 - .24*fissure;
        float moss = smoothstep(.83,.99,tilt*.42 + bed*.59 + chips*.24);
        paint = mix(paint,vec3(.422,.52,.297),moss*.84);
        paint *= .67 + .33*smoothstep(.10,.40,p.y);
    }
    ALBEDO = OUTPUT_IS_SRGB ? paint : pow(paint,vec3(2.2));
    ROUGHNESS = .96;
}
