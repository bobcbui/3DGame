extends SceneTree
## Bake the face and hair pickers from the lobby portrait rig and lighting.
## Run with a graphics device: Godot --path . --script res://tests/hairstyle_atlas.gd
## Add -- --preview to render into build/ without changing the shipped portraits.

const Profile := preload("res://scripts/character_profile.gd")
const Preview := preload("res://scripts/avatar_preview.gd")
const CELL := 160
const HAIR_GRID := Vector2i(5, 8)
const FACE_GRID := Vector2i(3, 12)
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
	var groups := Profile.FEATURE_GROUPS
	var count := Profile.Portrait.feature_start(gender, groups.size()) if faces else choices.size()
	var first_component := Profile.Portrait.feature_start(gender, 0)
	if ceili(count / float(grid.x)) != grid.y:
		push_error("Portrait grid size does not match profile options for " + gender)
		return null
	var rig := studio.avatar
	# The rear view separates braids, buns and ponytails that share a fringe.
	rig.rotation.y = deg_to_rad(9.0 if faces else 147.0)
	studio.camera.size = 0.64 if faces else 1.38
	studio.camera.position.x = 0.035 if faces else -0.10
	var sheet := Image.create_empty(CELL * grid.x, CELL * grid.y, false, Image.FORMAT_RGBA8)
	var seen := {}
	for index in count:
		var data := Profile.defaults(gender)
		var group := -1
		if faces and index >= first_component:
			group = 0
			while index >= Profile.Portrait.feature_start(gender, group + 1):
				group += 1
			var option := index - Profile.Portrait.feature_start(gender, group)
			data.merge(Profile.feature_choice(gender, group, option), true)
			rig.rotation.y = deg_to_rad(42.0 if group == 1 else 0.0)
		elif index >= choices.size():
			data.merge(Profile.portrait_choice(gender, index - choices.size()), true)
			rig.rotation.y = 0
		elif faces:
			data.merge(Profile.face_choice(gender, index), true)
		else:
			data.merge(Profile.hair_choice(gender, index), true)
			data.hair_color = "#ad7352"
			for designs: Array in Profile.Portrait.DESIGNS.values():
				for design: Dictionary in designs:
					if design.hair == index: data.hair_color = design.hair_color
			rig.rotation.y = deg_to_rad(12.0 if index in [20, 22, 23, 28] else 147.0)
		data.wardrobe = {"top":"night_jacket", "pants":"denim", "shoes":"cream_shoes"}
		rig.build(data)
		var eye_y := rig.skeleton.to_global(Vector3.UP * rig.eye_y).y
		studio.camera.position.y = eye_y - (0.04 if faces else 0.115)
		if group >= 0:
			# The final row shows brow shape without the fringe.
			for source in rig.sources:
				if group == 4 and source.has("hair_variant"): source.node.hide()
			var lip_y := rig.skeleton.to_global(Vector3.UP * rig.mouth_y).y
			var eye_x := absf(rig.skeleton.to_global(Vector3.RIGHT * rig.eye_x).x)
			studio.camera.size = [.205, .19, .186, .448, .229][group]
			studio.camera.position.x = [eye_x, .136, 0., 0., eye_x][group]
			studio.camera.position.y = [eye_y, lerpf(lip_y,eye_y,.5), lip_y, eye_y-.063, eye_y+.046][group]
		for frame in 3:
			await RenderingServer.frame_post_draw
		var cell := studio.get_viewport().get_texture().get_image()
		cell.convert(Image.FORMAT_RGBA8)
		cell.resize(CELL, CELL, Image.INTERPOLATE_LANCZOS)
		cell.fix_alpha_edges()
		var key := hash(cell.get_data())
		if cell.is_invisible() or seen.has(key):
			push_error("Empty or repeated portrait for %s %s" % [gender, index])
			return null
		seen[key] = true
		var tile := Vector2i(index % grid.x, floori(float(index) / grid.x))
		sheet.blit_rect(cell, Rect2i(Vector2i.ZERO, cell.get_size()), tile * CELL)
	return sheet
