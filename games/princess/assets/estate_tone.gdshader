shader_type canvas_item;
render_mode unshaded, blend_disabled;

// Resolve the world only, before the HUD. Keep the toe open for moonlit paths.
uniform sampler2D landscape : hint_screen_texture, repeat_disable, filter_linear;

void fragment() {
	vec2 p = SCREEN_UV;
	vec2 d = SCREEN_PIXEL_SIZE * 1.45;
	vec3 base = texture(landscape,p).rgb;
	vec3 nearby = .25 * (texture(landscape,p+d).rgb+texture(landscape,p-d).rgb
		+texture(landscape,p+vec2(d.x,-d.y)).rgb+texture(landscape,p+vec2(-d.x,d.y)).rgb);
	vec3 c = base + clamp((base-nearby)*.19,vec3(-.035),vec3(.035));
	float luma = dot(base,vec3(.2126,.7152,.0722));
	float light = smoothstep(.14,.86,luma);
	vec3 tint = mix(vec3(-.015,.002,.028),vec3(.026,.008,-.016),light);
	c += (tint + .19*(c-.44)) * 4.*base*(1.-base);
	vec2 offset = (p-.5)*2.;
	c *= 1.-.063*smoothstep(.46,1.9,dot(offset,offset));
	COLOR = vec4(clamp(c,vec3(0.),vec3(1.)),1.);
}
