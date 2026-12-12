extends RefCounted
## Materials are owned by their wearer or scene, never by the geometry cache.

static func pbr(tint := Color.WHITE, roughness := .82, metallic := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.roughness = clampf(roughness, 0.0, 1.0)
	material.metallic = clampf(metallic, 0.0, 1.0)
	return material


static func painted(roughness := .82, srgb := false) -> StandardMaterial3D:
	var material := pbr(Color.WHITE, roughness)
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = srgb
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


static func npr(shader: Shader, parameters := {}) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	for key in parameters:
		material.set_shader_parameter(key, parameters[key])
	return material
