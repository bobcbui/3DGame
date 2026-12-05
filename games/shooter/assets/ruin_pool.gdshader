shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled, unshaded;
varying vec2 pool;
void vertex(){ pool=VERTEX.xz; }
void fragment(){
	float ripples=sin(pool.x*1.75+pool.y*.73-TIME*1.18)+sin(pool.y*2.2-pool.x*.61+TIME*.89);
	float drift=sin(pool.x*.27+pool.y*.39+TIME*.32);
	float glint=smoothstep(1.58,1.99,ripples+drift*.2);
	float rim=smoothstep(11.65,12.77,length(pool));
	vec3 deep=vec3(.055,.28,.30);
	vec3 shallow=vec3(.16,.50,.43);
	ALBEDO=mix(deep,shallow,rim*.80+drift*.12)+glint*vec3(.16,.25,.24);
	ALPHA=.67+rim*.17+glint*.10;
}
