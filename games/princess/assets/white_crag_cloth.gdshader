shader_type spatial;
varying vec3 cloth_point;
void vertex() {
	cloth_point=VERTEX;
}
void fragment() {
	float curl=cloth_point.z*37.0+sin(cloth_point.y*21.0)*1.5+abs(cloth_point.x)*6.0;
	float stripes=smoothstep(0.56,0.74,cos(curl))*smoothstep(0.12,0.39,abs(cloth_point.x));
	float thread=sin(cloth_point.z*410.0)*sin(cloth_point.y*390.0)*0.018;
	ALBEDO=mix(vec3(.80,.78,.67),vec3(.070,.087,.13),stripes)+thread;
	ROUGHNESS=.88;
}
