extends SceneTree
## Measure the actual face shader, rather than the thumbnail atlas. The portrait
## camera, crop and rig-specific feature positions below are intentionally fixed.
const Preview := preload("res://scripts/avatar_preview.gd")
const Profile := preload("res://scripts/character_profile.gd")
var viewport: SubViewport
var output := ""
var problems := 0
var count := 0

func _initialize() -> void:
	_run.call_deferred()

func _portrait_stage() -> Preview:
	assert(DisplayServer.get_name() != "headless")
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		output = args[0]
		assert(DirAccess.make_dir_recursive_absolute(output) == OK)
	viewport = SubViewport.new()
	viewport.size = Vector2i(696, 852)
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var preview := Preview.new()
	viewport.add_child(preview)
	preview.setup(2.09, 7.3, false, true)
	return preview

func _run() -> void:
	var preview := _portrait_stage()
	var rig := preview.avatar
	for style in 3:
		var base := Profile.defaults("male" if style == 2 else "female")
		base.outfit_base = mini(style, 1)
		rig.build(base)
		rig._next_blink = 60.0
		preview.camera.position = Vector3(0, rig.eye_y * rig.model.scale.y - .045, 2.12 if style == 2 else 1.92)
		for tick in 54: rig.animate(1. / 60.)
		for shade in [false, true]:
			var lights := {}
			if shade:
				for light in preview.get_children():
					if light is DirectionalLight3D:
						lights[light] = [light.light_energy, light.light_color]
						light.light_energy *= .53
						light.light_color = light.light_color.lerp(Color("ccdded"), .67)
			for angle in [0, -40, 40]:
				rig.rotation.y = deg_to_rad(angle)
				for frame in 3: await RenderingServer.frame_post_draw
				var image := viewport.get_texture().get_image()
				assert(image.get_size() == viewport.size)
				var id := "rig%d-%s-%d" % [style, "shade" if shade else "sun", angle]
				if not output.is_empty():
					var path := output.path_join(id + ".png")
					assert(not FileAccess.file_exists(path))
					assert(image.save_png(path) == OK)
				if angle == 0: _inspect(image, style, id)
				count += 1
			for light in lights:
				light.light_energy = lights[light][0]
				light.light_color = lights[light][1]
		# Skin changes reuse the same rig and must update only its face ink.
		var before := _ink_strength(rig)
		rig.build(base.merged({"skin_color":"#865c4b"}, true))
		assert(before > .5 and _ink_strength(rig) < .25)
		rig.rotation.y = deg_to_rad(40.)
		for frame in 3: await RenderingServer.frame_post_draw
		if not output.is_empty():
			var image := viewport.get_texture().get_image()
			var path := output.path_join("rig%d-dark-40.png" % style)
			assert(not FileAccess.file_exists(path))
			assert(image.save_png(path) == OK)
		count += 1
		rig.build(base)
		assert(is_equal_approx(_ink_strength(rig), before))
	viewport.free()
	await process_frame
	print("frames=", count, " failures=", problems)
	if problems == 0: print("CHARACTER_PORTRAIT_RENDER_OK")
	quit(int(problems > 0))

func _ink_strength(rig: MorphAvatar) -> float:
	for source: Dictionary in rig.sources:
		for i in source.roles.size():
			var role: String = source.roles[i]
			if "Face" in role and role.ends_with("_SKIN"):
				return source.materials[i].next_pass.get_shader_parameter("portrait_ink_mix")
	return -1.

func _inspect(image: Image, style: int, id: String) -> void:
	_inspect_eyes(image, style, id)
	var y: int = [455, 463, 460][style]
	var samples: Array[float] = []
	var dark := 0
	for row in range(y - 20, y + 10):
		for col in range(326, 371):
			var value := image.get_pixel(col, row).get_luminance() * 255.
			samples.append(value)
			if value < 184.: dark += 1
	samples.sort()
	var median := samples[samples.size() / 2]
	# Avoid a second dark paint stroke on top of the sculpted nose shadow.
	var ratio := samples[67] / maxf(median, 1.)
	print(id, " nose p05/median=%.3f median=%.1f dark=%d" % [ratio, median, dark])
	if median < 80. or median > 250. or ratio < .85:
		problems += 1

func _inspect_eyes(image: Image, style: int, id: String) -> void:
	# This narrow crop sits just below the pupil on the front, open-eyed
	# portraits. Keep the small glint, while preserving the dye either side.
	var x: int = [270, 273, 281][style]
	var y: int = [405, 403, 404][style]
	for centre in [x, image.get_width() - x]:
		var clipped := 0
		var rgb := Vector3.ZERO
		for row in range(y - 4, y + 6):
			for col in range(centre - 10, centre + 11):
				var c := image.get_pixel(col, row)
				if maxf(c.r, maxf(c.g, c.b)) > .993: clipped += 1
				rgb += Vector3(c.r, c.g, c.b)
		rgb /= 210.
		var contrast := rgb.x - rgb.z if style == 2 else rgb.z - rgb.x
		print(id, " iris x=", centre, " clipped=", clipped, "/210 dye=", rgb)
		if clipped > 35 or contrast < .10 or rgb.y < .12: problems += 1
