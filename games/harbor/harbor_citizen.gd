extends CharacterBody3D

const Rig := preload("res://scripts/rigged_avatar.gd")
const Car := preload("res://games/harbor/harbor_car.gd")
const FULL_ANIMATION_DISTANCE_SQUARED := 10.0 * 10.0
const HALF_ANIMATION_DISTANCE_SQUARED := 24.0 * 24.0
const CAPTION_DISTANCE_SQUARED := 15.0 * 15.0

static var _next_animation_phase := 0

var avatar: MorphAvatar
var caption: Label3D
var display_name := ""
var dialogue: PackedStringArray = []
var route: PackedVector3Array = []
var route_index := 0
var _pause_left := 0.0
var _startled_left := 0.0
var _startle_direction := Vector3.ZERO
var _animation_phase := 0
var _animation_elapsed := 0.0

func setup(profile: Dictionary, waypoints: PackedVector3Array, lines: PackedStringArray) -> void:
	display_name = str(profile.get("name", "港口居民"))
	dialogue = lines
	route = waypoints
	if route.is_empty():
		return
	_animation_phase = _next_animation_phase
	_next_animation_phase = (_next_animation_phase + 1) % 4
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
	var distance_squared := Vector2(to_focus.x, to_focus.z).length_squared()
	caption.visible = distance_squared < CAPTION_DISTANCE_SQUARED
	_animation_elapsed += delta
	if _startled_left > 0.0:
		_startled_left = maxf(0.0, _startled_left - delta)
		velocity.x = _startle_direction.x * 1.85
		velocity.z = _startle_direction.z * 1.85
		velocity.y = -3.0
		avatar.rotation.y = lerp_angle(avatar.rotation.y, atan2(_startle_direction.x, _startle_direction.z), minf(delta * 10.0, 1.0))
		move_and_slide()
		_animate(1.85)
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
	# Movement and collisions still tick every frame. Spread the distant pose solves across frames.
	var stride := 1
	if distance_squared > HALF_ANIMATION_DISTANCE_SQUARED:
		stride = 4
	elif distance_squared > FULL_ANIMATION_DISTANCE_SQUARED:
		stride = 2
	if stride == 1 or (Engine.get_physics_frames() + _animation_phase) % stride == 0:
		_animate(pace)

func _animate(pace: float) -> void:
	avatar.animate(_animation_elapsed, pace, is_on_floor())
	_animation_elapsed = 0.0

func react_to_horn(source: Vector3) -> void:
	var away := global_position - source
	away.y = 0.0
	if away.length_squared() < 0.01:
		away = Vector3.RIGHT.rotated(Vector3.UP, avatar.rotation.y)
	_startle_direction = away.normalized()
	_startled_left = maxf(_startled_left, 1.15)
	avatar.play_combat_pose("flinch")
