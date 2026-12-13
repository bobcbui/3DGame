extends "res://scripts/studio.gd"
## The album uses the workshop controls with the character already in the room.

const Album := preload("res://scripts/lobby_album.gd")
var room_preview: Preview
var embedded_presets: VBoxContainer

func _build_ui() -> void:
	var body := VBoxContainer.new()
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	body.add_theme_constant_override("separation", 12)
	add_child(body)
	var views := HBoxContainer.new()
	views.add_theme_constant_override("separation", 7)
	body.add_child(views)
	_add_view_buttons(views, true)
	spacer(views)
	var framing := HBoxContainer.new()
	framing.add_theme_constant_override("separation", 4)
	_add_framing_buttons(framing)
	views.add_child(framing)
	spacer(views)
	_add_compare_button(views)
	_build_editor_controls(body, false)
	embedded_presets = VBoxContainer.new()
	embedded_presets.name = "MaleAppearancePresets"
	face_tools.add_child(embedded_presets)
	face_tools.move_child(embedded_presets, 1)
	_build_presets(embedded_presets, true)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 9)
	body.add_child(actions)
	undo_button = workshop_button("撤销", "undo", _undo)
	redo_button = workshop_button("重做", "redo", _redo)
	actions.add_child(undo_button)
	actions.add_child(redo_button)
	spacer(actions)
	save_button = workshop_button("保存修改", "save", _finish_character, true)
	actions.add_child(save_button)
	_refresh_history()
	_build_toast()

func _build_world() -> void:
	avatar = room_preview.avatar
	camera = room_preview.camera
	viewport = room_preview.get_viewport() as SubViewport
	viewport.size_changed.connect(_resize_preview)

func _resize_preview() -> void:
	if visible and view_mode == 1 and is_instance_valid(avatar.model):
		_focus_avatar()

func _set_wardrobe_mode(active: bool) -> void:
	_end_compare()
	compare_button.visible = not active
	face_tools.visible = not active
	wardrobe_tools.visible = active
	if active:
		_select_wardrobe_slot(wardrobe_slot)
	else:
		_frame_category()

func open_page(wardrobe: bool) -> void:
	show()
	set_process(true)
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	_set_wardrobe_mode(wardrobe)

func _portrait_zoom(index: int) -> float:
	if index != 1: return super._portrait_zoom(index)
	var distance := 2.12 if avatar.masculine else 1.92
	if viewport.size.x < 2 or viewport.size.y < 2: return distance
	# Fit the swept width once. Rotating the model should never pump the lens.
	var radius := .14 if avatar.masculine else .154
	var strands := avatar.hair_accessory.strands
	if is_instance_valid(strands) and strands.mesh:
		var bounds := strands.mesh.get_aabb()
		var side := maxf(-bounds.position.x, bounds.end.x)
		# Include the depth of a three-quarter turn and the pivot behind the eyes.
		radius = maxf(side * 1.24, bounds.end.z + .01)
		radius = maxf(radius, .16 if avatar.masculine else .202)
	elif not avatar.masculine and int(avatar.settings.bangs) != 1:
		radius = .216 # Victoria's side tail is part of the base mesh.
	var aspect := float(viewport.size.x) / viewport.size.y
	var half_angle := tan(deg_to_rad(camera.fov * .5)) * aspect
	var scale_at_neutral := avatar.model.scale.x / Profile.height_factor(avatar.settings)
	return maxf(distance, radius * scale_at_neutral / (half_angle * .94))

func _set_portrait(index: int) -> void:
	view_mode = index
	_focus_avatar(true)
	_refresh_selection()

func _refresh_selection() -> void:
	super._refresh_selection()
	if is_instance_valid(embedded_presets):
		embedded_presets.visible = category == Pane.FACE

func workshop_button_style(control: Button, primary: bool, _glass := false) -> void:
	Album.button_skin(control, primary, Vector2(10, 6), 12)

func _style_choice(control: Button, selected: bool, presentation := "") -> void:
	if presentation == "catalog" and selected:
		var frame := Album.paper(Album.PETAL, Album.CHERRY, 13, Vector2(9, 7))
		frame.set_border_width_all(2)
		control.add_theme_stylebox_override("normal", frame)
	else:
		workshop_button_style(control, selected)

