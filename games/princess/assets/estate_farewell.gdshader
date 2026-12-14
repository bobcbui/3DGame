shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform float progress : hint_range(0., 1.) = 0.;
uniform vec3 origin;
uniform float height = 1.;
uniform vec4 edge : source_color = vec4(1., .90, .57, 1.);
uniform vec4 body : source_color = vec4(.25, .55, .69, 1.);
varying vec3 local_point;
void vertex(){
	local_point=((MODEL_MATRIX*vec4(VERTEX,1.)).xyz-origin)/height;
	VERTEX+= (inverse(MODEL_MATRIX)*vec4(0.,progress*progress*height*.22,0.,0.)).xyz;
}
void fragment(){
	vec3 cell=floor(local_point*24.);
	float fleck=fract(sin(dot(cell,vec3(42.31,61.73,7.63)))*12653.16);
	float d=local_point.y+.20*fleck-progress*1.65;
	if(d<0.)discard;
	float rim=1.-abs(dot(normalize(NORMAL),VIEW));
	ALBEDO=mix(body.rgb,edge.rgb,clamp(.85*rim+1.-smoothstep(.04,.19,d),0.,1.));
	ALPHA=(.62+.31*rim)*(1.-smoothstep(.55,1.,progress));
}
