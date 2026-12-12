extends SceneTree
## Run with the project's Compatibility renderer. Compare each crown with and without hair.
const Studio := preload("res://scripts/studio.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Dresser := preload("res://games/cultivation/cultivation_wardrobe_dresser.gd")
const NPC := preload("res://games/cultivation/cultivation_npc_appearance.gd")

var studio: Studio
var samples := 0
var inspected := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Crown visibility checks require the 3D renderer")
		quit(1)
		return
	studio = (load("res://tests/studio_preview.tscn") as PackedScene).instantiate()
	studio.managed = true
	studio.editing = true
	root.add_child(studio)
	studio.set_process(false)
	var marker := Shader.new()
	marker.code = """shader_type spatial;
		render_mode unshaded, cull_disabled;
		uniform float rim;
		varying float height;
		void vertex() { height = VERTEX.y; }
		void fragment() { ALBEDO = height >= rim ? vec3(0, 1, 0) : vec3(0.05); }"""
	for size_value: float in [0.0, 50.0, 100.0]:
		for style in [0, 1, 2]:
			for id: String in studio.avatar.headwear.HATS:
				var profile := Profile.defaults().merged({"outfit_base": int(style == 1), "bangs": style, "face_width": size_value, "face_length": size_value, "hair_volume": size_value, "hair_length": 100.0}, true)
				var dresser := Dresser.new()
				var avatar := studio.avatar
				var shared := id in ["field_hat", "navy_cap", "berry_beanie"]
				if shared:
					profile.wardrobe = {"hat": id}
				# Each NPC owns its role attachments for its entire lifetime.
				avatar.current_style = -1
				studio.data = profile
				studio._update_avatar()
				dresser.bind(avatar, profile)
				if id == "cloud_cap":
					dresser.present({"head": id, "hair": "ink_ponytail"}, [])
				elif not shared:
					NPC.dress(avatar, "ferry" if id == "reed_hat" else "guide")
				var hat: MeshInstance3D = avatar.wardrobe_nodes.hat.get_child(0) if shared else avatar._overlay_hat
				var paint := ShaderMaterial.new()
				paint.shader = marker
				paint.set_shader_parameter("rim", avatar.headwear.HATS[id][0].z + 0.006)
				hat.material_override = paint
				# Look onto the exterior. Hair hanging below the brim can legitimately
				# occlude the opposite inner wall when viewed from underneath.
				var y := avatar.head_y * avatar.model.scale.y
				studio.camera.position = Vector3(0, y + 1.32, 2.3)
				studio.camera.look_at(Vector3(0, y + 0.25, 0))
				var head := avatar.skeleton.find_bone("J_Bip_C_Head")
				var rest := avatar.skeleton.get_bone_pose_rotation(head)
				for turn in [0.0, 1.0]:
					avatar.skeleton.set_bone_pose_rotation(head, rest * Quaternion(Vector3.FORWARD, 0.30 * turn) * Quaternion(Vector3.RIGHT, 0.18 * turn))
					for angle: float in [0.0, 0.92, 1.6, PI]:
						avatar.rotation.y = angle
						var bare := await _capture(true)
						var worn := await _capture(false)
						var counts := _compare(bare, worn)
						samples += 1
						inspected += counts.x
						if counts.x < 100 or counts.y > 0:
							failures += 1
							printerr("%s style %s turn %s angle %s size %s: %s covered of %s crown pixels" % [id, style, turn, angle, size_value, counts.y, counts.x])
	print("MORPH_HAT_CROWN_RENDER samples=%d inspected=%d failures=%d" % [samples, inspected, failures])
	quit(int(failures > 0))

func _capture(hidden: bool) -> Image:
	for paint in studio.avatar.headwear._hair:
		paint.set_shader_parameter("wardrobe_hidden", hidden)
	# The control image must expose any skin or outline protruding through the crown too.
	for source in studio.avatar.sources:
		for i in source.roles.size():
			if "Face" in source.roles[i] and String(source.roles[i]).ends_with("_SKIN"):
				var skin: ShaderMaterial = source.materials[i]
				skin.set_shader_parameter("wardrobe_hidden", hidden)
				(skin.next_pass as ShaderMaterial).set_shader_parameter("wardrobe_hidden", hidden)
	if is_instance_valid(studio.avatar._overlay_hair):
		studio.avatar._overlay_hair.visible = not hidden
	for frame in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := studio.viewport.get_texture().get_image()
	image.resize(240, 240, Image.INTERPOLATE_NEAREST)
	return image

func _compare(bare: Image, worn: Image) -> Vector2i:
	var count := Vector2i.ZERO
	for y in range(2, bare.get_height() - 2):
		for x in range(2, bare.get_width() - 2):
			if not _green(bare, x, y):
				continue
			# Ignore the two-pixel antialiased silhouette.
			if _green(bare, x-2, y) and _green(bare, x+2, y) and _green(bare, x, y-2) and _green(bare, x, y+2):
				count.x += 1
				count.y += int(not _green(worn, x, y))
	return count

func _green(image: Image, x: int, y: int) -> bool:
	var pixel := image.get_pixel(x, y)
	return pixel.g > 0.84 and pixel.r < 0.15 and pixel.b < 0.15

