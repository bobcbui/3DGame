extends Node3D

const Characters := preload("res://engine/character/character_factory.gd")
const Avatar = Characters.Hybrid

var camera: Camera3D
var avatar: Avatar

func setup(focus: float, distance: float, show_platform := true, portrait_light := false) -> void:
	var env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("e2e7ff")
	environment.ambient_light_energy = 0.59 if show_platform else 0.70
	if portrait_light:
		environment.ambient_light_energy = 0.43
		environment.ambient_light_color = Color("e2e7ff")
		# A neutral studio surround is reflected by the eyes and metal fittings.
		# The lobby and portrait renderer each supply their own visible background.
		var surround := ProceduralSkyMaterial.new()
		surround.sky_top_color = Color("b2c6da")
		surround.sky_horizon_color = Color("eadfce")
		surround.ground_horizon_color = Color("aeaab0")
		surround.ground_bottom_color = Color("544e57")
		surround.sun_angle_max = 0.0
		var sky := Sky.new()
		sky.sky_material = surround
		environment.sky = sky
		environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.environment = environment
	add_child(env)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-25, -28, 0)
	key.light_color = Color("fff1df")
	key.light_energy = 0.55 if show_platform else 0.77
	if portrait_light:
		key.rotation_degrees = Vector3(-28, -34, 0)
		key.light_color = Color("fff2e4")
		key.light_energy = 0.83
	add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-12, 125, 0)
	fill.light_color = Color("ded6ff")
	fill.light_energy = 0.15 if portrait_light else 0.13
	add_child(fill)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-24, 139, 0) if portrait_light else Vector3(-30, 170, 0)
	rim.light_color = Color("c7e3ff")
	rim.light_energy = 0.44 if portrait_light else 0.18
	add_child(rim)
	camera = Camera3D.new()
	camera.fov = 35
	camera.position = Vector3(0, focus, distance)
	add_child(camera)
	camera.look_at(Vector3(0, focus, 0))
	avatar = Characters.detailed()
	if portrait_light:
		avatar.direct_light_gain = 0.93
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
	platform_mesh.rings = 0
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
