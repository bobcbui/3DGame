shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;

uniform vec4 accent : source_color = vec4(.28,.93,.9,1.);
uniform vec2 cursor_offset = vec2(0.);
uniform float marker = 0.;

void vertex() {
	VERTEX.y+=.065;
}

void fragment() {
	vec2 p=UV-cursor_offset;
	float r=length(p);
	float aa=clamp(fwidth(r)*.55,.001,.029);
	if (r>=1.) discard;
	float a=atan(p.y,p.x+.00001);
	float wave=sin(6.*a+TIME*2.);
	float rim=smoothstep(.968-aa,.968+aa,r);
	float border=smoothstep(.943-aa,.943+aa,r);
	float inset=(1.-smoothstep(.003,.012+aa,abs(.90-r)))*smoothstep(-.2,.28,wave);
	float pin=marker>0.? 1.-smoothstep(.005,.014+aa,abs(r-marker)):0.;
	float ink=max(rim,max(pin,inset*.74));
	vec3 base=mix(accent.rgb,accent.rgb*.29,border);
	ALBEDO=mix(base,mix(accent.rgb,vec3(1.),.68+.26*wave),ink);
	ALPHA=mix(.21+.16*r+.08*border,.96,max(ink,.76*border))*(1.-smoothstep(1.-aa,1.,r));
}
