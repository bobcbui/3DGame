extends CharacterBody3D

const Rig := preload("res://scripts/rigged_avatar.gd")
const Car := preload("res://games/harbor/harbor_car.gd")

var avatar: MorphAvatar
var caption: Label3D
var display_name := ""
var dialogue: PackedStringArray = []
var route: PackedVector3Array = []
var route_index := 0
var _pause_left := 0.0
var _line_index := 0
var _startled_left := 0.0
var _startle_direction := Vector3.ZERO

func setup(profile: Dictionary, waypoints: PackedVector3Array, lines: PackedStringArray) -> void:
	display_name = str(profile.get("name", "港口居民"))
	dialogue = lines
	route = waypoints
	if route.is_empty():
		return
	position = route[0]
	floor_snap_length = 0.24
	collision_layer = 0
	collision_mask = 1 | Car.BODY_LAYER
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.25
	capsule.height = 1.68
	var hull := CollisionShape3D.new()
	hull.position.y = 0.84
	hull.shape = capsule
	add_child(hull)
	avatar = Rig.spawn_in_world(self, profile, 0.0)
	caption = Label3D.new()
	caption.position.y = 1.93
	caption.font = preload("res://assets/ui_font.ttc")
	caption.font_size = 34
	caption.outline_size = 8
	caption.pixel_size = 0.0044
	caption.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	caption.text = display_name
	add_child(caption)
	_pause_left = 0.35

func tick(delta: float, focus: Vector3) -> void:
	var to_focus := focus - global_position
	var distance := Vector2(to_focus.x, to_focus.z).length()
	caption.visible = distance < 15.0
	if _startled_left > 0.0:
		_startled_left = maxf(0.0, _startled_left - delta)
		velocity.x = _startle_direction.x * 1.85
		velocity.z = _startle_direction.z * 1.85
		velocity.y = -3.0
		avatar.rotation.y = lerp_angle(avatar.rotation.y, atan2(_startle_direction.x, _startle_direction.z), minf(delta * 10.0, 1.0))
		move_and_slide()
		avatar.animate(delta, 1.85, is_on_floor())
		return
	var pace := 0.0
	if route.size() > 1:
		_pause_left = maxf(0.0, _pause_left - delta)
		var target := route[route_index]
		var offset := target - position
		offset.y = 0.0
		if offset.length() < 0.42:
			route_index = (route_index + 1) % route.size()
			_pause_left = 0.45
			velocity.x = 0.0
			velocity.z = 0.0
		else:
			var direction := offset.normalized()
			if _pause_left <= 0.0:
				pace = 1.05
				velocity.x = direction.x * pace
				velocity.z = direction.z * pace
				avatar.rotation.y = lerp_angle(avatar.rotation.y, atan2(direction.x, direction.z), minf(delta * 7.0, 1.0))
			else:
				velocity.x = move_toward(velocity.x, 0.0, delta * 5.0)
				velocity.z = move_toward(velocity.z, 0.0, delta * 5.0)
	else:
		velocity.x = move_toward(velocity.x, 0.0, delta * 5.0)
		velocity.z = move_toward(velocity.z, 0.0, delta * 5.0)
	velocity.y = -3.0
	move_and_slide()
	avatar.animate(delta, pace, is_on_floor())

func react_to_horn(source: Vector3) -> void:
	var away := global_position - source
	away.y = 0.0
	if away.length_squared() < 0.01:
		away = Vector3.RIGHT.rotated(Vector3.UP, avatar.rotation.y)
	_startle_direction = away.normalized()
	_startled_left = maxf(_startled_left, 1.15)
	avatar.play_combat_pose("flinch")

func next_line() -> String:
	if dialogue.is_empty():
		return "欢迎来到潮汐港。"
	var line := dialogue[_line_index % dialogue.size()]
	_line_index += 1
	return line
