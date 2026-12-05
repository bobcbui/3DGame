extends Control

const Catalog := preload("res://scripts/model_catalog.gd")
var _initial_yaw := 0.0
var _initial_pitch := 0.04
var _extent := Vector3.ONE
var yaw := 0.0
var pitch := 0.04
var zoom := 1.0
var spinning := false
var model: Node3D
var _mount := Node3D.new()
var _camera := Camera3D.new()
var _viewport := SubViewport.new()
var _bounds: AABB
var _has_bounds := false

func _ready() -> void:
	focus_mode = Control.FOCUS_CLICK
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	var wash := GradientTexture2D.new()
	wash.gradient = Gradient.new()
	wash.gradient.colors = PackedColorArray([Color("fff8ed"), Color("f4e1df"), Color("e2cbd4")])
	wash.gradient.offsets = PackedFloat32Array([0, 0.75, 1])
	wash.fill = GradientTexture2D.FILL_RADIAL
	wash.fill_from = Vector2(0.5, 0.4)
	wash.fill_to = Vector2(1.08, 0.98)
	var background := TextureRect.new()
	background.texture = wash
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var frame := SubViewportContainer.new()
	frame.stretch = true
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.msaa_3d = Viewport.MSAA_2X
	frame.add_child(_viewport)
	_viewport.gui_disable_input = true
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("f0e7fd")
	env.environment.ambient_light_energy = 0.67
	_viewport.add_child(env)
	_light(Vector3(-35, -34, 0), Color("fff3df"), 0.83)
	_light(Vector3(-16, 120, 0), Color("e0ddff"), 0.38)
	_viewport.add_child(_mount)
	_viewport.add_child(_camera)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	resized.connect(_update_camera)
	reset_view()

func _light(angles: Vector3, color: Color, energy: float) -> void:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = angles
	light.light_color = color
	light.light_energy = energy
	_viewport.add_child(light)

func show_asset(catalog: Catalog, id: String, profile: Dictionary) -> bool:
	if is_instance_valid(model):
		_mount.remove_child(model)
		model.free()
	_has_bounds = false
	_mount.transform = Transform3D.IDENTITY
	reset_view()
	model = catalog.instantiate_model(id, profile, _mount)
	if model == null:
		return false
	_measure(model, Transform3D.IDENTITY)
	if not _has_bounds:
		return false
	var factor := 2.0 / maxf(_bounds.size.length(), 0.001)
	_mount.scale = Vector3.ONE * factor
	_mount.position = -_bounds.get_center() * factor
	_extent = _bounds.size * factor
	var portrait := id == Catalog.CURRENT or (id.begins_with("res://assets/characters/") and id.ends_with(".glb"))
	_initial_yaw = 0.0 if portrait else (1.12 if _extent.z > _extent.x * 1.25 else 0.36)
	_initial_pitch = 0.04 if portrait else 0.30
	reset_view()
	return true

func _measure(node: Node, parent_transform: Transform3D) -> void:
	var pose := parent_transform
	if node is Node3D:
		if not node.visible:
			return
		pose *= node.transform
	if node is MeshInstance3D and node.mesh:
		var box: AABB = pose * node.mesh.get_aabb()
		if box.is_finite() and box.size.length_squared() > 0.0000000001:
			_bounds = _bounds.merge(box) if _has_bounds else box
			_has_bounds = true
	for child in node.get_children():
		_measure(child, pose)

func reset_view() -> void:
	yaw = _initial_yaw
	pitch = _initial_pitch
	zoom = 1.0
	_update_camera()

func _update_camera() -> void:
	if not _camera.is_inside_tree():
		return
	var aspect := size.x / maxf(size.y, 1.0)
	var framing := _projected_size(_initial_yaw, _initial_pitch, aspect)
	_camera.size = maxf(framing, _projected_size(yaw, pitch, aspect)) * 1.20 / zoom
	_camera.position = Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * 5.0
	_camera.look_at(Vector3.ZERO, Vector3.UP)

# Extents projected onto the camera axes. Keep the initial scale unless a new angle needs more room.
func _projected_size(azimuth: float, elevation: float, aspect: float) -> float:
	var right := Vector3(cos(azimuth), 0.0, -sin(azimuth))
	var up := Vector3(-sin(azimuth) * sin(elevation), cos(elevation), -cos(azimuth) * sin(elevation))
	return maxf(0.01, maxf(_extent.dot(up.abs()), _extent.dot(right.abs()) / maxf(aspect, 0.01)))

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		yaw = wrapf(yaw - event.relative.x * 0.012, -PI, PI)
		pitch = clampf(pitch + event.relative.y * 0.007, -1.35, 1.35)
		_update_camera()
		accept_event()
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP: zoom = minf(3.5, zoom * 1.12)
			MOUSE_BUTTON_WHEEL_DOWN: zoom = maxf(0.45, zoom / 1.12)
			MOUSE_BUTTON_LEFT: grab_focus()
			_: return
		_update_camera()
		accept_event()

func _process(delta: float) -> void:
	if spinning and is_instance_valid(model):
		yaw = wrapf(yaw + delta * 0.65, -PI, PI)
		_update_camera()

