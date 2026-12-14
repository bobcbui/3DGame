extends SceneTree
## Bake the face and hair pickers from the lobby portrait rig and lighting.
## Run with a graphics device: Godot --path . --script res://tests/hairstyle_atlas.gd
## Add -- --preview to render into build/ without changing the shipped portraits.

const Profile := preload("res://scripts/character_profile.gd")
const Preview := preload("res://scripts/avatar_preview.gd")
const CELL := 160
const HAIR_GRID := Vector2i(5, 8)
const FACE_GRID := Vector2i(3, 3)
const OUTPUT := "res://assets/characters/hairstyles"

func _initialize() -> void:
	call_deferred("_bake")

func _bake() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Portraits need a rendering device.")
		quit(1)
		return
	var preview := "--preview" in OS.get_cmdline_user_args()
	var folder := "res://build" if preview else OUTPUT
	var error := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	if error != OK:
		push_error(error_string(error))
		quit(1)
		return
	var viewport := SubViewport.new()
	viewport.size = Vector2i.ONE * CELL * 3
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.transparent_bg = true
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var studio := Preview.new()
	viewport.add_child(studio)
	studio.setup(1.4, 1.0, false, true)
	studio.camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	var sheets := {}
	for gender: String in Profile.GENDERS:
		for faces: bool in [true, false]:
			var sheet := await _sheet(studio, gender, faces)
			if not sheet:
				quit(1)
				return
			sheets[("faces_" if faces else "") + gender] = sheet
	for key: String in sheets:
		var file := folder + ("/lookbook-" if preview else "/") + key + ".png"
		error = sheets[key].save_png(file)
		if error != OK:
			push_error("Cannot write %s (%s)" % [file, error_string(error)])
			quit(1)
			return
		print("Wrote ", file)
	quit()

func _sheet(studio: Preview, gender: String, faces: bool) -> Image:
	var grid := FACE_GRID if faces else HAIR_GRID
	var choices := Profile.face_styles(gender) if faces else Profile.hair_styles(gender)
	if choices.size() != grid.x * grid.y:
		push_error("Portrait grid size does not match profile options for " + gender)
		return null
	var rig := studio.avatar
	# The rear view separates braids, buns and ponytails that share a fringe.
	rig.rotation.y = deg_to_rad(9.0 if faces else 147.0)
	studio.camera.size = 0.64 if faces else 1.38
	studio.camera.position.x = 0.035 if faces else -0.10
	var sheet := Image.create_empty(CELL * grid.x, CELL * grid.y, false, Image.FORMAT_RGBA8)
	var seen := {}
	for index in choices.size():
		var data := Profile.defaults(gender)
		if faces:
			data.merge(Profile.face_choice(gender, index), true)
		else:
			data.merge(Profile.hair_choice(gender, index), true)
			data.hair_color = Profile.LOOKS[index - 20][2] if index in [20, 21, 22, 23] else "#ad7352"
			rig.rotation.y = deg_to_rad(12.0 if index in [20, 22, 23, 28] else 147.0)
		data.wardrobe = {"top":"night_jacket", "pants":"denim", "shoes":"cream_shoes"}
		rig.build(data)
		var eye_y := rig.skeleton.to_global(Vector3.UP * rig.eye_y).y
		studio.camera.position.y = eye_y - (0.04 if faces else 0.115)
		for frame in 3:
			await RenderingServer.frame_post_draw
		var cell := studio.get_viewport().get_texture().get_image()
		cell.convert(Image.FORMAT_RGBA8)
		cell.resize(CELL, CELL, Image.INTERPOLATE_LANCZOS)
		cell.fix_alpha_edges()
		var key := hash(cell.get_data())
		if cell.is_invisible() or seen.has(key):
			push_error("Empty or repeated portrait for %s %s" % [gender, choices[index]])
			return null
		seen[key] = true
		var tile := Vector2i(index % grid.x, floori(float(index) / grid.x))
		sheet.blit_rect(cell, Rect2i(Vector2i.ZERO, cell.get_size()), tile * CELL)
	return sheet
