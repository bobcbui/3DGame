extends PanelContainer
## One isolated 3D turntable for the whole bestiary. Only a selection or a
## change of view requests a frame, so the idle guide has no extra 3D pass.
const Beast := preload("res://games/princess/princess_wildling.gd")
const Style := preload("res://games/princess/estate_ui_style.gd")
const SIZE := Vector2i(720,650)

var kind := -1
var actor: Beast
var view := SubViewport.new()
var camera := Camera3D.new()
var lens := TextureRect.new()
var title := Label.new()
var subtitle := Label.new()
var _sun := DirectionalLight3D.new()
var _rim := DirectionalLight3D.new()
var _bounds: Array[AABB] = []
var _yaw := 0.0
var _pitch := 0.0
var _zoom := 1.0
var _dragging := false
var _hover := Timer.new()
var _pending: Callable

func _ready() -> void:
	name = "BeastView"
	custom_minimum_size.x = 390
	add_theme_stylebox_override("panel",Style.surface(Color("192645"),Style.EDGE,16,Vector2(15,16)))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",8)
	add_child(column)
	title.add_theme_font_size_override("font_size",26)
	column.add_child(title)
	subtitle.add_theme_font_size_override("font_size",15)
	subtitle.add_theme_color_override("font_color",Style.MUTED)
	column.add_child(subtitle)
	_hover.one_shot = true
	_hover.wait_time = .16
	_hover.timeout.connect(func(): _pending.call())
	add_child(_hover)
	var stage := Control.new()
	stage.size_flags_vertical = SIZE_EXPAND_FILL
	stage.draw.connect(_draw_plinth)
	column.add_child(stage)
	stage.add_child(lens)
	lens.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	lens.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	lens.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	lens.mouse_filter = MOUSE_FILTER_STOP
	lens.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	lens.gui_input.connect(_control)
	var tip := Label.new()
	tip.text = "拖动旋转     滚轮缩放     双击复位"
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.add_theme_font_size_override("font_size",14)
	tip.add_theme_color_override("font_color",Style.MUTED)
	column.add_child(tip)
	view.size = SIZE
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_2X
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(view)
	lens.texture = view.get_texture()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.TRANSPARENT
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("edf5ff")
	camera.environment = env
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	view.add_child(camera)
	camera.current = true
	_sun.rotation_degrees = Vector3(-44,-15,0)
	_sun.light_color = Color("fff1de")
	view.add_child(_sun)
	_rim.rotation_degrees = Vector3(-32,145,0)
	_rim.light_color = Color("b5deff")
	view.add_child(_rim)

func hover(callback: Callable) -> void:
	_pending = callback
	_hover.start()

func cancel_hover() -> void:
	_hover.stop()

func _draw_plinth() -> void:
	var stage := lens.get_parent() as Control
	var scale_factor := minf(lens.size.x/SIZE.x,lens.size.y/SIZE.y)
	var r := scale_factor*SIZE.x*.38
	var center := lens.size*.5+Vector2.DOWN*(SIZE.y*.393*scale_factor)
	stage.draw_set_transform(center,0,Vector2(1,.16))
	stage.draw_circle(Vector2.ZERO,r,Color("07143470"),true,-1,true)
	stage.draw_arc(Vector2.ZERO,r,0,TAU,92,Color("90d2f165"),1.6,true)
	stage.draw_set_transform(Vector2.ZERO)

func display(species: int, action: String, count: int, tint: Color) -> void:
	cancel_hover()
	if kind == species: return
	if actor: actor.free()
	kind = species
	title.text = Beast.SPECIES[kind][0]
	title.add_theme_color_override("font_color",tint)
	subtitle.text = "%s    /    %s    /    已讨伐 %d 次" % [Beast.Fauna.TITLES[Beast.Fauna.tier(kind)],action,count]
	actor = Beast.new()
	actor.setup(Vector3.ZERO,kind)
	actor.process_mode = PROCESS_MODE_DISABLED
	view.add_child(actor)
	# Fit the meshes only, excluding hidden effects and ground telegraphs.
	_bounds.clear()
	var meshes := actor.visual.find_children("*","MeshInstance3D",true,false)
	if actor.visual is MeshInstance3D: meshes.append(actor.visual)
	for part: MeshInstance3D in meshes:
		if part.mesh and part.is_visible_in_tree():
			_bounds.append(part.global_transform*part.get_aabb())
	var pale := kind in [7,9,30,32,46]
	camera.environment.ambient_light_energy = .34 if pale else .55
	_sun.light_energy = .43 if pale else .90
	_rim.light_energy = .32 if pale else .72
	_reset_camera()

func _reset_camera() -> void:
	_yaw = deg_to_rad(-34. if not Beast.Fauna.is_slime(kind) else 20.)
	_pitch = deg_to_rad(-14.)
	_zoom = 1.
	_frame()

func _frame() -> void:
	if _bounds.is_empty(): return
	var orientation := Basis(Vector3.UP,_yaw)*Basis(Vector3.RIGHT,_pitch)
	var inverse := Transform3D(orientation.transposed(),Vector3.ZERO)
	var box := inverse*_bounds[0]
	for i in range(1,_bounds.size()):
		box = box.merge(inverse*_bounds[i])
	var extent := maxf(box.size.x*SIZE.y/SIZE.x,box.size.y)
	camera.size = extent*1.055/_zoom
	camera.transform = Transform3D(orientation,orientation*box.get_center()+orientation.z*(box.size.z+2.))
	view.render_target_update_mode = SubViewport.UPDATE_ONCE

func _control(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed and not event.double_click
			if event.double_click: _reset_camera()
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			_zoom = clampf(_zoom*(1.12 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1./1.12),.80,2.5)
			_frame()
	elif _dragging and event is InputEventMouseMotion:
		_yaw = wrapf(_yaw+event.relative.x*.012,-PI,PI)
		_pitch = clampf(_pitch+event.relative.y*.008,-1.12,.4)
		_frame()
	lens.accept_event()
