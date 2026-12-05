shader_type spatial;
render_mode unshaded, cull_disabled, depth_prepass_alpha;

uniform bool brook = false;
uniform bool splash = false;

uniform vec4 stones[4];
uniform vec2 directions[4];
uniform bool split_flow = false;
uniform sampler2D terrain_heights : filter_nearest, repeat_disable;
uniform vec4 survey_rect;
varying float surface_y;
varying vec2 surface_xz;
void vertex() {
	vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	surface_xz=p.xz;
	surface_y=p.y;
}

float spray_hash(vec2 cell) {
	vec3 v = fract(vec3(cell.xyx)*vec3(.1031,.11369,.13787));
	v += dot(v,v.yzx+19.19);
	return fract((v.x+v.y)*v.z);
}
float flow_noise(vec2 p) {
	vec2 cell=floor(p), f=fract(p);
	f=f*f*(3.0-2.0*f);
	return mix(mix(spray_hash(cell),spray_hash(cell+vec2(1.,0.)),f.x),
		mix(spray_hash(cell+vec2(0.,1.)),spray_hash(cell+vec2(1.)),f.x),f.y);
}
float bed_height(ivec2 pixel) {
	vec2 code=texelFetch(terrain_heights,pixel,0).rg*255.0;
	return code.r+code.g/256.0-8.0;
}
float water_depth() {
	// Interpolate the same triangle that supports the player's feet.
	vec2 size=vec2(textureSize(terrain_heights,0));
	vec2 p=clamp((surface_xz-survey_rect.xy)/survey_rect.zw*size-.5,vec2(0.),size-1.001);
	ivec2 i=ivec2(floor(p));
	vec2 f=fract(p);
	float b=bed_height(i+ivec2(1,0)), c=bed_height(i+ivec2(0,1));
	float ground;
	if (f.x+f.y<=1.0) {
		float a=bed_height(i);
		ground=a+(b-a)*f.x+(c-a)*f.y;
	} else {
		float d=bed_height(i+ivec2(1,1));
		ground=d+(c-d)*(1.-f.x)+(b-d)*(1.-f.y);
	}
	return max(0.,surface_y-ground);
}
void fragment() {
	if (brook) {
		float lateral=UV.x;
		float foam=0.0;
		float quiet=0.0;
		if (split_flow) {
			for (int i=0; i<4; i++) {
				vec2 delta=surface_xz-stones[i].xy;
				vec2 dir=directions[i];
				float along=dot(delta,dir)/stones[i].w;
				float side=dot(delta,vec2(-dir.y,dir.x))/stones[i].z;
				float around=exp(-.53*along*along-.71*side*side);
				lateral-=.48*side*around;
				float rim=length(vec2(side,along));
				foam=max(foam,(1.0-smoothstep(.07,.34,abs(rim-.94)))*(1.0-smoothstep(-.25,.52,along)));
				quiet=max(quiet,smoothstep(.32,1.2,along)*(1.0-smoothstep(1.5,4.1,along))*(1.0-smoothstep(.28,1.28,abs(side))));
			}
		}
		float depth=water_depth();
		float channel=smoothstep(.12,.61,depth);
		float wake=flow_noise(vec2(lateral*5.5,UV.y*9.0+TIME*2.2));
		float drift=flow_noise(vec2(lateral*3.1+1.7,UV.y*3.4+TIME*.84));
		float ripple=smoothstep(.67,.89,wake)*smoothstep(.47,.75,drift);
		float broken=smoothstep(.58,.85,sin(UV.y*24.0+TIME*6.0+drift*5.0));
		float lip=split_flow ? smoothstep(194.0,197.2,-surface_xz.y) : 0.0;
		float froth=clamp(foam*(.65+.35*wake)+lip*ripple*.70,0.0,1.0);
		float glint=(.09*wake+.23*broken*ripple)*(1.-.87*quiet);
		vec3 water=mix(vec3(.22,.64,.62),vec3(.055,.35,.42),channel);
		ALBEDO=mix(water,vec3(.88,.96,.90),clamp(froth+glint,0.0,1.0));
		float edge=smoothstep(0.0,.12,min(UV.x,1.0-UV.x));
		ALPHA=edge*clamp(mix(.29,.80,channel)+.16*ripple+.56*froth,0.0,.95);
	} else if (splash) {
		vec2 p=UV*2.0-1.0;
		vec2 drift=vec2(TIME*.22,-TIME*.12);
		float cloud=flow_noise(p*4.7+drift)*.63+flow_noise(p*12.0-drift)*.37;
		float edge=length(p*vec2(.96,1.12))+.32*(cloud-.5);
		float froth=(1.0-smoothstep(.12,.84,edge))*(.52+.48*cloud);
		float broken=sin(edge*31.0-TIME*2.5+cloud*4.2);
		float ripples=smoothstep(.65,.99,broken)*smoothstep(.24,.49,edge)*(1.0-smoothstep(.54,1.,edge))*smoothstep(.30,.74,cloud);
		ALBEDO=mix(vec3(.55,.82,.81),vec3(.94,.99,.98),smoothstep(.18,.85,cloud));
		ALPHA=clamp(froth+ .45*ripples,0.0,.92);
	} else {
		float travel=UV.y+TIME*.94;
		float x=UV.x;
		float bend=.48*sin(travel*1.24+x*9.0)+.21*sin(travel*2.58-x*7.0);
		float ribbon=sin(x*40.0+bend*1.73+.72*sin(x*16.+travel*.88));
		float fine=sin(x*129.0+bend*2.69+.76*sin(x*27.-travel*1.64));
		float strands=.50+.50*ribbon;
		float opening=smoothstep(.40,.96,sin(x*22.+.64*sin(travel*.90)+.44*sin(x*8.-travel*.60)));
		float veil=smoothstep(-.58,.80,.65*ribbon+.23*fine+.19*sin(x*11.+travel*.64));
		float foam=smoothstep(.59,.92,.47*ribbon+.34*fine+.19*sin(travel*2.3+9.*x));
		float edge=min(UV.x,1.0-UV.x);
		float fringe=smoothstep(.004,.082,edge+.038*(strands-.5));
		ALBEDO=mix(vec3(.30,.70,.76),vec3(.81,.95,.95),veil);
		ALBEDO=mix(ALBEDO,vec3(.98,1.,1.),foam);
		ALPHA=fringe*(.43+.40*veil+.15*foam)*(1.0-.62*opening);
	}
}
