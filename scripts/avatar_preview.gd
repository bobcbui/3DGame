extends Node3D

const Avatar = preload("res://scripts/rigged_avatar.gd")

var camera: Camera3D
var avatar: Avatar

func setup(focus: float, distance: float, show_platform := true) -> void:
	var env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("e2e7ff")
	environment.ambient_light_energy = 0.59 if show_platform else 0.70
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.environment = environment
	add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-25, -28, 0)
	key.light_color = Color("fff1df")
	key.light_energy = 0.55 if show_platform else 0.77
	add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-12, 125, 0)
	fill.light_color = Color("ded6ff")
	fill.light_energy = 0.13
	add_child(fill)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-30, 170, 0)
	rim.light_color = Color("c7e3ff")
	rim.light_energy = 0.18
	add_child(rim)
	camera = Camera3D.new()
	camera.fov = 35
	camera.position = Vector3(0, focus, distance)
	add_child(camera)
	camera.look_at(Vector3(0, focus, 0))
	avatar = Avatar.new()
	add_child(avatar)
	if not show_platform:
		var shade := MeshInstance3D.new()
		var footprint := PlaneMesh.new()
		footprint.size = Vector2(1.09, 0.67)
		shade.mesh = footprint
		shade.position.y = -0.019
		shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://assets/foot_contact.gdshader")
		paint.set_shader_parameter("strength", 0.51)
		shade.material_override = paint
		add_child(shade)
		return
	var platform_mesh := CylinderMesh.new()
	platform_mesh.top_radius = 1.3
	platform_mesh.bottom_radius = 1.3
	platform_mesh.height = 0.055
	platform_mesh.radial_segments = 96
	var platform := MeshInstance3D.new()
	platform.mesh = platform_mesh
	platform.position.y = -0.04
	var platform_mat := StandardMaterial3D.new()
	platform_mat.albedo_color = Color("425c74")
	platform.material_override = platform_mat
	add_child(platform)
