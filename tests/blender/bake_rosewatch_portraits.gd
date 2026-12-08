extends SceneTree
## Render the imported rig with the game's materials. Pass an output directory after --.

const Preview := preload("res://scripts/avatar_preview.gd")
const Profile := preload("res://scripts/character_profile.gd")

func _initialize() -> void:
	create_timer(45.0).timeout.connect(func(): quit(1))
	_render.call_deferred()

func _render() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or DisplayServer.get_name() == "headless":
		printerr("Use graphical Godot and pass one output directory.")
		quit(1)
		return
	var folder := args[0]
	assert(DirAccess.make_dir_recursive_absolute(folder) == OK)
	var stage := SubViewport.new()
	stage.size = Vector2i(512, 512)
	stage.own_world_3d = true
	stage.transparent_bg = true
	stage.msaa_3d = Viewport.MSAA_4X
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(stage)
	var preview := Preview.new()
	stage.add_child(preview)
	preview.setup(3.57, 1.73, false, true)
	for child: Node in preview.get_children():
		if child is MeshInstance3D:
			child.hide()
	for i in Profile.MALE_PRESETS.size():
		var data := Profile.defaults("male").merged(Profile.MALE_PRESETS[i][1], true)
		preview.avatar.build(data)
		preview.avatar.rotation.y = .21
		_position_camera(preview.camera, preview.avatar.eye_y * preview.avatar.model.scale.y - .055, 1.73)
		var photo := await _photo(stage)
		photo.resize(160, 160, Image.INTERPOLATE_LANCZOS)
		assert(photo.save_png(folder.path_join("rosewatch_%d.png" % i)) == OK)
	preview.avatar.build(Profile.defaults("male"))
	preview.avatar.rotation.y = .37
	for shot in [
		["top", "_Tops_", 2.40, 3.90],
		["pants", "_Bottoms_", 1.35, 4.05],
		["shoes", "_Shoes_", .24, 1.29],
	]:
		for source: Dictionary in preview.avatar.sources:
			var has_garment := false
			for i in source.roles.size():
				var role: String = source.roles[i]
				var visible := role.begins_with("Rosewatch_Wear_") and role.contains(shot[1])
				has_garment = has_garment or visible
				if source.materials[i].shader == Preview.Avatar.TOON:
					source.materials[i].set_shader_parameter("wardrobe_hidden", not visible)
					var outline := source.materials[i].next_pass as ShaderMaterial
					if outline:
						outline.set_shader_parameter("wardrobe_hidden", not visible)
			source.node.visible = has_garment
		_position_camera(preview.camera, shot[2], shot[3])
		var photo := await _photo(stage)
		photo.resize(240, 240, Image.INTERPOLATE_LANCZOS)
		assert(photo.save_webp(folder.path_join("rosewatch_" + shot[0] + ".webp"), false) == OK)
	print("ROSEWATCH_PORTRAITS_OK")
	quit()

func _position_camera(camera: Camera3D, height: float, distance: float) -> void:
	camera.position = Vector3(0,height,distance)
	camera.look_at(Vector3(0,height,0))

func _photo(stage: SubViewport) -> Image:
	for i in 4:
		await RenderingServer.frame_post_draw
	var result := stage.get_texture().get_image()
	assert(not result.is_empty())
	return result
