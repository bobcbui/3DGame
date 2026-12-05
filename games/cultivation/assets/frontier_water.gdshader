shader_type spatial;
render_mode unshaded, cull_disabled;
varying vec2 site;
void vertex() { site = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz; }
void fragment() {
	float wash = sin(dot(site,vec2(.15,.24)) + TIME*.48);
	float ripples = sin(site.y*4.3 + .65*sin(site.x*.81 + TIME) + TIME*1.45);
	float glint = smoothstep(.94,1.0,ripples) * smoothstep(.36,.91,wash) * .22;
	float horizon = pow(1.0 - clamp(dot(normalize(NORMAL),normalize(VIEW)),0.0,1.0), 2.5);
	ALBEDO = mix(vec3(.082,.32,.34), vec3(.30,.56,.62), .25 + horizon*.60 + wash*.09) + glint * vec3(.59,.75,.67);
}
