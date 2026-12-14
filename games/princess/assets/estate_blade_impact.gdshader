shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;

uniform float age = 0.;
uniform float angle = 0.;
uniform float power = 1.;
uniform vec3 tint : source_color = vec3(1.,.68,.22);
varying float opacity;

void vertex() {
	// Orient with the actual incoming stroke. Keep the width legible at
	// grazing angles while the centre of every spark travels in 3-D.
	vec3 ray = VERTEX;
	float u = UV.x;
	float w = UV.y;
	float seed = UV2.y;
	float s = sin(angle);
	float c = cos(angle);
	ray.xy = mat2(vec2(c,s),vec2(-s,c)) * ray.xy;
	float width;
	vec3 axis;
	if (UV2.x < 1.5) {
		bool main_cut = UV2.x < .5;
		float t = clamp(age / (main_cut ? .20 : .115),0.,1.);
		float draw = smoothstep(0.,.057,age);
		ray.z = main_cut ? -.38 : .07;
		axis = normalize(ray);
		float length_scale = main_cut ? .65 : .31;
		float start = -.5 + .8*smoothstep(.25,1.,t);
		float along = mix(start,.13+.49*draw,u);
		VERTEX = axis * along * (2.*length_scale*power);
		VERTEX.z += power*.14*(1.-4.*(u-.5)*(u-.5));
		width = (main_cut ? .064 : .042)*power*(1.-.8*t)*sin(PI*u);
		opacity = 1.-smoothstep(.19,.97,t);
	} else {
		float time = max(0.,age-seed*.036);
		float t = min(1.,time/(.19+.166*seed));
		float speed = (1.4+2.75*seed)*power;
		vec3 velocity = ray*speed + vec3(0.,.89,.16);
		float stamp = max(0.,time-(1.-u)*(.091-.068*t));
		VERTEX = velocity*stamp*(1.-.77*stamp);
		VERTEX.y -= 4.9*stamp*stamp;
		axis = velocity*(1.-1.54*time)-vec3(0.,9.8*time,0.);
		width = (.012+.009*seed)*power*sin(PI*u)*(.99-.51*t);
		opacity = smoothstep(0.,.035,time)*(1.-smoothstep(.44,1.,t));
	}
	vec2 tangent = (mat3(MODELVIEW_MATRIX)*axis).xy;
	vec2 normal = vec2(-tangent.y,tangent.x)/max(.001,length(tangent));
	VERTEX += transpose(mat3(MODELVIEW_MATRIX))*vec3(normal*width*w,0.);
}

void fragment() {
	float side = abs(UV.y);
	float core = 1.-smoothstep(.16,.56,side);
	vec3 amber = tint*vec3(1.,.60,.25);
	ALBEDO = mix(mix(amber,tint,1.-side),vec3(1.,.987,.83),core);
	ALPHA = opacity*(1.-smoothstep(.53,1.,side))*(.72+.28*core);
}
