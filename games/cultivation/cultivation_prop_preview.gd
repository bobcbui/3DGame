extends PanelContainer
## A static studio portrait of the same mesh used in the world.

func show_item(id: String, model: ArrayMesh, angle := 0.0) -> void:
	name = "ItemModelPreview"
	set_meta("prop_id", id)
	custom_minimum_size.y = 126
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color("233033")
	frame.border_color = Color("52605a")
	frame.set_corner_radius_all(8)
	frame.set_border_width_all(1)
	frame.set_content_margin_all(1)
	add_theme_stylebox_override("panel", frame)

	var surface := SubViewportContainer.new()
	surface.stretch = true
	surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(surface)
	var view := SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.gui_disable_input = true
	view.msaa_3d = Viewport.MSAA_2X
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	surface.add_child(view)
	view.size_changed.connect(func(): view.render_target_update_mode = SubViewport.UPDATE_ONCE)
	visibility_changed.connect(func():
		if is_visible_in_tree():
			view.render_target_update_mode = SubViewport.UPDATE_ONCE)
	var anchor := Node3D.new()
	view.add_child(anchor)
	var item := MeshInstance3D.new()
	item.name = "DisplayMesh"
	item.mesh = model
	item.rotation.y = 0.12
	anchor.add_child(item)
	var bounds := model.get_aabb()
	var center := bounds.get_center()
	var span := maxf(bounds.size.x, maxf(bounds.size.y, bounds.size.z))
	item.rotate(Vector3.BACK, angle)
	item.position = center - item.basis * center
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = span * (1.33 if is_zero_approx(angle) else 0.78)
	camera.current = true
	anchor.add_child(camera)
	camera.position = center + Vector3(1.28, 0.87, 3.3) * span
	camera.transform = camera.transform.looking_at(center, Vector3.UP)
	var environment := Environment.new()
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("d8e8e4")
	environment.ambient_light_energy = 0.73
	camera.environment = environment
	_add_light(anchor, Vector3(-37, -21, 0), Color("ffefd8"), 0.92)
	_add_light(anchor, Vector3(-18, 141, 0), Color("c9e9ff"), 0.45)

static func _add_light(parent: Node3D, angle: Vector3, tint: Color, energy: float) -> void:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = angle
	light.light_color = tint
	light.light_energy = energy
	parent.add_child(light)
