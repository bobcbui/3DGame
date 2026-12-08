extends SceneTree
## Run with a real renderer: godot --path . --script res://tests/render_preview.gd

func _initialize() -> void:
	call_deferred("_render")

func _settle() -> void:
	var end_time := Time.get_ticks_msec() + 800
	while Time.get_ticks_msec() < end_time:
		await process_frame
	await RenderingServer.frame_post_draw

func _render() -> void:
	var studio = load("res://tests/studio_preview.tscn").instantiate()
	root.add_child(studio)
	await _settle()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://artifacts"))
	assert(root.get_texture().get_image().save_png("res://artifacts/studio-preview.png") == OK)
	studio._select_category(studio.Pane.HAIR)
	studio._set_bangs(1)
	studio._toggle_portrait()
	studio._set_view(-0.15)
	await _settle()
	assert(root.get_texture().get_image().save_png("res://artifacts/fringe-review.png") == OK)
	studio._set_bangs(2)
	studio._set_view(0.35)
	await _settle()
	assert(root.get_texture().get_image().save_png("res://artifacts/layered-review.png") == OK)
	studio._enter_world()
	await _settle()
	assert(root.get_texture().get_image().save_png("res://artifacts/meadow-preview.png") == OK)
	print("MORPH_RENDER_OK: studio, hairstyles and playable meadow captured")
	quit()
