extends RefCounted
## Small procedural wear effects shared by drivable vehicles.

static func attach_smoke(parent: Node3D, origin: Vector3, radius := 0.16) -> CPUParticles3D:
	var emitter := CPUParticles3D.new()
	emitter.name = "WearSmoke"
	emitter.position = origin
	emitter.amount = 18
	emitter.lifetime = 1.65
	emitter.emitting = false
	emitter.local_coords = false
	emitter.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	emitter.emission_sphere_radius = radius
	var process := ParticleProcessMaterial.new()
	process.direction = Vector3(0.0, 0.86, 0.50)
	process.spread = 36.0
	process.initial_velocity_min = 0.28
	process.initial_velocity_max = 0.92
	process.gravity = Vector3(0.0, 0.32, 0.0)
	process.scale_min = 0.42
	process.scale_max = 1.18
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.20, 0.68, 1.0])
	gradient.colors = PackedColorArray([
		Color(0.26, 0.30, 0.32, 0.0),
		Color(0.30, 0.34, 0.36, 0.38),
		Color(0.35, 0.38, 0.40, 0.25),
		Color(0.40, 0.43, 0.45, 0.0),
	])
	var ramp := GradientTexture1D.new()
	ramp.gradient = gradient
	process.color_ramp = ramp
	emitter.process_material = process
	var puff := SphereMesh.new()
	puff.radius = 0.48
	puff.height = 0.96
	puff.radial_segments = 8
	puff.rings = 5
	var image := Image.create(48, 48, false, Image.FORMAT_RGBA8)
	for y in 48:
		for x in 48:
			var distance := Vector2(x - 23.5, y - 23.5).length() / 23.5
			var alpha := pow(maxf(0.0, 1.0 - distance), 1.7)
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
	var soft_mask := ImageTexture.create_from_image(image)
	var surface := StandardMaterial3D.new()
	surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	surface.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	surface.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	surface.vertex_color_use_as_albedo = true
	surface.albedo_texture = soft_mask
	surface.albedo_color = Color(0.64, 0.69, 0.71, 0.72)
	puff.material = surface
	emitter.draw_pass_1 = puff
	emitter.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(emitter)
	return emitter
