shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform sampler2D horizon_paint : source_color, filter_linear, repeat_disable;
uniform sampler2D scene_color : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D survey : filter_linear, repeat_disable;
uniform vec4 survey_rect;
uniform float level;
uniform vec4 deep : source_color = vec4(0.045, 0.49, 0.62, 1.0);
uniform vec4 rim : source_color = vec4(0.26, 0.78, 0.68, 1.0);
varying vec2 water_xz;

void vertex() { water_xz=(MODEL_MATRIX*vec4(VERTEX,1.0)).xz; }

void fragment() {
	vec2 shore=(UV-0.5)*2.24;
	float radius=length(shore);
	if (radius>1.12) { discard; }
	vec2 p=water_xz;
	float a=sin(dot(p,vec2(2.27,0.88))+TIME*1.28 + .50*sin(p.y*1.12));
	float b=sin(dot(p,vec2(-1.38,2.48))-TIME*1.04 + .64*sin(p.x*.57));
	float c=sin(dot(p,vec2(4.8,3.1))+a+b+TIME*1.56);
	vec3 normal=normalize(vec3(a*.037+c*.012,1.0,b*.040-c*.012));
	vec3 view_world=normalize(mat3(INV_VIEW_MATRIX)*VIEW);
	vec3 ray=reflect(-view_world,normal);
	float u=abs(fract(atan(ray.x,ray.z)/TAU+.42)*2.0-1.0);
	float v=clamp(.765-asin(clamp(ray.y,-1.0,1.0))*1.10,.002,.998);
	vec3 reflected=texture(horizon_paint,vec2(u,v)).rgb;
	vec3 dir=mat3(VIEW_MATRIX)*ray;
	vec3 origin=VERTEX+mat3(VIEW_MATRIX)*normal*.13;
	for (int i=1;i<=10;i++) {
		float distance_along=float(i*i)*.18;
		vec3 sample_pos=origin+dir*distance_along;
		if (sample_pos.z>=-.08) { break; }
		vec4 clip=PROJECTION_MATRIX*vec4(sample_pos,1.0);
		vec2 uv=clip.xy/clip.w*.5+.5;
		if (any(lessThan(uv,vec2(.008))) || any(greaterThan(uv,vec2(.992)))) { break; }
		float depth=textureLod(scene_depth,uv,0.0).r;
		#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		float ndc=depth*2.0-1.0;
		#else
		float ndc=depth;
		#endif
		vec4 hit=INV_PROJECTION_MATRIX*vec4(uv*2.0-1.0,ndc,1.0);
		float crossed=(hit.z/hit.w)-sample_pos.z;
		if (crossed>0.0 && crossed<0.35+distance_along*.09) {
			reflected=mix(reflected,textureLod(scene_color,uv,0.5).rgb,.80);
			break;
		}
	}
	float fresnel=pow(1.0-max(dot(normal,view_world),0.0),2.5);
	float caustic=pow(max(0.0,1.0-abs(a+b*.72+c*.28)*2.7),3.0);
	float glitter=smoothstep(.88,1.0,c*.44+a*.29+b*.27);
	vec2 code=texture(survey,(p-survey_rect.xy)/survey_rect.zw).rg*255.0;
	float depth=max(0.,level-(code.r+code.g/256.-8.0));
	float shelf=1.0-smoothstep(.18,2.25,depth);
	vec3 pool=mix(deep.rgb,rim.rgb,shelf);
	pool+=vec3(.13,.23,.16)*caustic*shelf;
	ALBEDO=mix(pool,reflected,.10+.64*fresnel)+vec3(.67,.80,.78)*glitter;
	ALPHA=mix(.93,.35,shelf);
}
