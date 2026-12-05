extends SceneTree

func _initialize() -> void:
	call_deferred("_render")

func _render() -> void:
	var studio = load("res://tests/studio_preview.tscn").instantiate()
	root.add_child(studio)
	studio.set_process(false) # Capture each preset at rest with its eyes open.
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/presets"))
	for i in 5:
		studio._apply_preset(i)
		studio.target_rotation = 0.0
		studio.avatar.rotation.y = 0
		studio.target_focus = studio.avatar.eye_y * 2.35 - 0.04
		studio.target_zoom = 1.8
		studio.camera.position = Vector3(0, studio.target_focus, studio.target_zoom)
		for frame in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var image: Image = studio.viewport.get_texture().get_image()
		var side := mini(image.get_width(), image.get_height())
		var cropped := image.get_region(Rect2i((image.get_width() - side) / 2, (image.get_height() - side) / 2, side, side))
		cropped.resize(128, 128, Image.INTERPOLATE_LANCZOS)
		assert(cropped.save_png("res://assets/presets/%d.png" % i) == OK)
	print("MORPH_PORTRAITS_OK")
	quit()
