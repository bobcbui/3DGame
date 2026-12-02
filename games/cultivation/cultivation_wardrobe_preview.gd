extends SubViewportContainer

const Profile := preload("res://scripts/character_profile.gd")
const AvatarPreview := preload("res://scripts/avatar_preview.gd")
const Dresser := preload("res://games/cultivation/cultivation_wardrobe_dresser.gd")
const Equipment := preload("res://games/cultivation/cultivation_equipment.gd")
const WeaponView := preload("res://games/cultivation/cultivation_weapon_view.gd")
const Cursor := preload("res://scripts/game_cursor.gd")
const DEFAULT_ANGLE := 0.30

var scene: AvatarPreview
var dresser := Dresser.new()
var orbit := DEFAULT_ANGLE
var _height := 1.08
var _span := 2.62
var _profile: Dictionary = {}
var _held_weapon := ""
var _weapon_view: BoneAttachment3D
var _dragging := false

func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	var stage := SubViewport.new()
	stage.name = "WardrobeViewport"
	stage.own_world_3d = true
	stage.transparent_bg = true
	stage.msaa_3d = Viewport.MSAA_2X
	stage.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(stage)
	Cursor.add_viewport_surface(stage, Control.CURSOR_DRAG)
	scene = AvatarPreview.new()
	stage.add_child(scene)
	scene.setup(_height, 4.2)
	scene.avatar.scale = Vector3.ONE * 0.55
	scene.avatar.direct_light_gain = 0.66
	scene.camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	scene.camera.keep_aspect = Camera3D.KEEP_HEIGHT
	_point_camera()

func present(profile: Dictionary, outfit: Dictionary, weapon_id: String, muted: Array[String]) -> void:
	var base := Profile.validate(profile)
	var changed := base != _profile
	if changed:
		_profile = base
		scene.avatar.build(base)
		dresser.bind(scene.avatar, base)
	dresser.present(outfit, muted)
	if changed or _held_weapon != weapon_id:
		if is_instance_valid(_weapon_view):
			_weapon_view.hide()
			_weapon_view.queue_free()
		_held_weapon = weapon_id
		var weapon := Equipment.weapon(weapon_id)
		_weapon_view = WeaponView.equip(scene.avatar, weapon)

func turn(radians: float) -> void:
	orbit = wrapf(orbit + radians, -PI, PI)
	_point_camera()

func reset_angle() -> void:
	orbit = DEFAULT_ANGLE
	_point_camera()

func focus_part(slot: String, close: bool) -> void:
	_height = 1.08
	_span = 2.62
	if close:
		match slot:
			"head", "hair", "face":
				_height = 1.94
				_span = 1.03
			"waist":
				_height = 1.12
				_span = 1.23
			"robe", "back":
				_height = 1.38
				_span = 1.78
	_point_camera()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		if (event.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0:
			_dragging = false
			return
		turn(-event.relative.x * 0.012)
		accept_event()

func _process(delta: float) -> void:
	if is_visible_in_tree() and not _profile.is_empty():
		scene.avatar.animate(delta)

func _point_camera() -> void:
	scene.camera.size = _span
	scene.camera.position = Vector3(sin(orbit) * 4.2, _height + 0.37, cos(orbit) * 4.2)
	scene.camera.look_at(Vector3(0.0, _height, 0.0))
