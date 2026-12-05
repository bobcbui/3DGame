shader_type spatial;
render_mode unshaded, cull_disabled, depth_prepass_alpha;
varying vec3 world_point;
void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}
void fragment() {
	float rim = UV2.x;
	float curl = .9*sin(UV.x*3.2+TIME*.57)+.62*cos(UV.y*5.2-UV.x*2.1-TIME*.45);
	float crest = sin(UV.y*23.0+curl+TIME*1.65);
	float fine = smoothstep(.78,1.0,crest);
	float shelf = smoothstep(.55,1.0,rim)*.64 + smoothstep(-.85,1.25,UV.x)*.29;
	vec3 water = mix(vec3(.115,.31,.39),vec3(.39,.64,.65),shelf);
	float sky = smoothstep(.52,.93,.55*sin(UV.x*6.5+UV.y*4.0+curl)+.45*cos(UV.x*4.6-.38*TIME));
	water += vec3(.075,.12,.13)*fine*(.12+.88*sky) + vec3(.035,.067,.069)*sky;
	// The cold lantern is on the north bank. Its reflection stretches toward the observer.
	vec2 lantern = vec2(.12,-1.0);
	vec2 toward_eye = normalize(CAMERA_POSITION_WORLD.xz-world_point.xz+UV-lantern+vec2(.00001));
	vec2 ray = UV-lantern;
	float along = dot(ray,toward_eye);
	float ripple = .052*sin(along*24.0+TIME*2.0)+.024*sin(along*39.0-TIME);
	float across = abs(ray.x*toward_eye.y-ray.y*toward_eye.x+ripple);
	float glow = exp(-across*across / (.004+.012*max(along,0.0))) * smoothstep(-.10,.16,along)*(1.0-smoothstep(.9,2.23,along));
	water += vec3(.48,.77,.89)*glow*(.42+.58*fine);
	ALBEDO = mix(water,vec3(.29,.265,.20),smoothstep(.85,1.0,rim)*.80);
	ALPHA = 1.0-smoothstep(.93,1.0,rim);
}
