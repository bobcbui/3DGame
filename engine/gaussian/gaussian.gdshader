shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
varying vec2 gaussian_uv;
varying vec4 rgba;

// Project each of the three covariance axes through the perspective Jacobian.
vec2 projected_axis(vec4 axis, vec2 ndc, vec2 pixels) {
	return (axis.xy - ndc * axis.w) * pixels;
}

void vertex() {
	mat4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX;
	vec4 center = clip[3];
	gaussian_uv = VERTEX.xy * 3.0;
	rgba = INSTANCE_CUSTOM;
	if (center.w <= 0.00001 || center.z < -center.w || center.z > center.w) {
		POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	} else {
		vec2 ndc = center.xy / center.w;
		vec2 pixels = VIEWPORT_SIZE * 0.5 / center.w;
		vec2 x = projected_axis(clip[0], ndc, pixels);
		vec2 y = projected_axis(clip[1], ndc, pixels);
		vec2 z = projected_axis(clip[2], ndc, pixels);
		vec3 u = vec3(x.x, y.x, z.x);
		vec3 v = vec3(x.y, y.y, z.y);
		float a = dot(u,u);
		float b = dot(u,v);
		float c = dot(v,v);
		// Low-pass subpixel Gaussians while preserving integrated opacity.
		float det = max(0.0, a*c - b*b);
		a += 0.3;
		c += 0.3;
		rgba.a *= sqrt(det / max(a*c - b*b, 0.000001));
		// Cholesky factor of the projected covariance.
		float lx = sqrt(a);
		float ly = b / lx;
		vec2 delta = vec2(lx, ly) * gaussian_uv.x;
		delta.y += sqrt(max(c - ly*ly, 0.0)) * gaussian_uv.y;
		POSITION = center + vec4(delta / pixels, 0.0, 0.0);
	}
}

void fragment() {
	float r2 = dot(gaussian_uv, gaussian_uv);
	if (r2 > 9.0) { discard; }
	ALBEDO = OUTPUT_IS_SRGB ? rgba.rgb : pow(rgba.rgb, vec3(2.2));
	ALPHA = min(0.995, rgba.a * exp(-0.5 * r2));
}
