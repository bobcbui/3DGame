shader_type spatial;
render_mode unshaded, cull_back, blend_mix, depth_draw_never, shadows_disabled;

uniform float age=0.;
uniform float remaining=0.;
uniform float impact=0.;
uniform vec4 blue : source_color=vec4(.32,.70,1.,1.);
uniform vec4 mint : source_color=vec4(.61,1.,.96,1.);
uniform vec4 core : source_color=vec4(1.,.93,.81,1.);

void fragment() {
	float rim=1.-max(0.,dot(normalize(NORMAL),VIEW));
	float v=UV.y-.5;
	float a=TAU*UV.x;
	float edge=smoothstep(.44,1.,rim);
	float phase=a*8.+age*1.8;
	float ribbon=.05*sin(phase*.5)+.024*sin(a*2.-age*2.4);
	float outline=abs(v-ribbon-.058);
	float orbit=1.-smoothstep(.002,.006,outline);
	float arc=1.-smoothstep(.001,.004,abs(v-ribbon-.035));
	float diamond=abs(fract(phase/TAU)-.5)*.30+outline;
	float gem=1.-smoothstep(.018,.025,diamond);
	float glint=.5+.5*sin(a*3.+age*4.);
	float line=(orbit+arc*.42)*(.18+.77*glint)+gem;
	float pulse=(1.-smoothstep(.0,.035,abs(v-.44+.8*impact)))*impact;
	float fade=smoothstep(.0,.12,age)*smoothstep(.0,.38,remaining);
	vec3 glass=mix(blue.rgb,mint.rgb,glint*.72+impact*.28);
	ALBEDO=mix(glass,core.rgb,clamp(gem+rim*rim*rim+pulse,0.,1.));
	ALPHA=fade*clamp(.03+impact*.07+edge*.47+line*.59+pulse*.55,0.,.88);
}
