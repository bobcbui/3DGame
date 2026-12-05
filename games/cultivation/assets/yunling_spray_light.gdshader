shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform bool rainbow = false;
uniform float phase = 0.0;
void vertex() {
	// Vertical billboards keep the spray upright as the player circles the waterfall.
	vec3 up = vec3(0.0, 1.0, 0.0);
	vec3 front = CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz;
	front = normalize(vec3(front.x + 0.0001, 0.0, front.z));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(cross(up, front), 0.0), vec4(up, 0.0), vec4(front, 0.0), MODEL_MATRIX[3]);
}
float hash2(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7))) * 4375.5453); }
float noise2(vec2 p) {
	vec2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f);
	return mix(mix(hash2(i),hash2(i+vec2(1,0)),f.x),mix(hash2(i+vec2(0,1)),hash2(i+1.0),f.x),f.y);
}
void fragment() {
	vec2 p=UV*2.0-1.0;
	if (rainbow) {
		vec2 arc=vec2(p.x,(1.0-UV.y)*1.21);
		float r=length(arc);
		float band=clamp((r-0.72)/0.15,0.0,1.0);
		vec3 spectrum=0.61+0.36*cos(TAU*(band*0.68+vec3(0.33,0.0,0.65)));
		ALBEDO=spectrum;
		ALPHA=exp(-pow((r-0.79)/0.065,2.0))*0.165*(0.45+0.55*noise2(vec2(p.x*3.0,p.y*5.0)+TIME*.03))*(1.0-smoothstep(0.75,1.0,abs(p.x)))*smoothstep(0.0,0.20,arc.y);
	} else {
		float drift=TIME*0.052+phase;
		float billows=noise2(vec2(p.x*4.0-drift,p.y*3.0))+0.35*noise2(p*9.0+drift);
		float density=(1.0-smoothstep(0.10,1.0,length(p*vec2(1.0,1.13)))) * smoothstep(0.18,0.90,billows);
		ALBEDO=mix(vec3(0.71,0.86,0.94),vec3(0.95,0.99,1.0),billows*.72);
		ALPHA=density*0.37;
	}
}
