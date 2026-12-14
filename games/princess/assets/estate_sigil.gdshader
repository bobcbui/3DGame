shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;

uniform vec4 accent : source_color = vec4(.34,.9,1.,1.);
uniform float phase : hint_range(0.,1.) = 0.;

float ink(float d,float width,float aa) {
	return 1.-smoothstep(max(0.,width-aa),width+aa,abs(d));
}

void vertex() {
	VERTEX.y+=.065;
}

void fragment() {
	float r=length(UV);
	float aa=clamp(fwidth(r)*.6,.001,.03);
	if (r>=1.) discard;
	float t=phase;
	float a=atan(UV.y,UV.x+.00001);
	// A fast wave strikes the outer line. A dimmer one follows inside it.
	float progress=1.-pow(1.-min(1.,t*3.4),2.);
	float lead=ink(r-.963*progress,.034,aa+.014)*(1.-smoothstep(.25,.47,t));
	float wake=ink(r+.16-t*2.25,.024,aa+.029)*(1.-smoothstep(.3,.54,t));
	float lit=smoothstep(.01,.21,t);
	float rim=ink(r-.965,.017,aa);
	float inner=ink(r-.888,.008,aa)*smoothstep(-.57,.16,sin(12.*a-2.8*t));
	// Six paired petals turn under the rim; the diamonds stay on the boundary.
	float petals=.45+.335*cos(6.*a+1.8*t);
	float lace=ink(r-petals,.013,aa*1.8)*smoothstep(.12,.68,r);
	float diamond=abs(r-.874)+.35*abs(sin(6.*a+.9*t));
	float gem=1.-smoothstep(.055-aa,.076+aa,diamond);
	float spark=pow(max(0.,cos(3.*a-8.*t)),12.);
	float line=lit*max(rim,max(gem,max(inner*.76,lace*.63)));
	float band=exp(-20.*abs(r-.946));
	float wave=lead+.53*wake;
	float life=(1.-smoothstep(.48,1.,t))*smoothstep(0.,.043,t);
	vec3 dark=accent.rgb*vec3(.36,.48,.65);
	vec3 body=mix(dark,accent.rgb,clamp(line+wave+.27,0.,1.));
	ALBEDO=mix(body,vec3(1.,.994,.96),clamp(line*(.43+.53*spark)+wave*.52,0.,1.));
	ALPHA=clamp(.85*line+.22*band*lit+.64*wave+.05*lit,0.,.96)*life*(1.-smoothstep(1.-aa,1.,r));
}
