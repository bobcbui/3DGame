extends CharacterBody3D

const Rig := preload("res://scripts/rigged_avatar.gd")
const Car := preload("res://games/harbor/harbor_car.gd")
const MAX_HEALTH := 60

var avatar: MorphAvatar
var caption: Label3D
var home: Vector3
var display_name: String
var health := MAX_HEALTH
var hostile := false
var _rest_left := 0.0
var _stun_left := 0.0
var _strike_left := 0.0
var _cooldown := 0.0
var _hull: CollisionShape3D

func setup(profile: Dictionary, point: Vector3) -> void:
	home = point
	position = point
	display_name = str(profile.name)
	floor_snap_length = 0.22
	collision_mask = 1 | Car.BODY_LAYER
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.34
	capsule.height = 1.78
	_hull = CollisionShape3D.new()
	_hull.position.y = 0.89
	_hull.shape = capsule
	add_child(_hull)
	avatar = Rig.spawn_in_world(self, profile, PI * 0.5)
	caption = Label3D.new()
	caption.position.y = 2.07
	caption.font = preload("res://assets/ui_font.ttc")
	caption.font_size = 38
	caption.outline_size = 9
	caption.pixel_size = 0.0045
	caption.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	caption.text = display_name
	add_child(caption)

func take_hit(power: int, direction: Vector3) -> bool:
	if health <= 0:
		return false
	health = maxi(0, health - power)
	_strike_left = 0.0
	_stun_left = 0.25
	velocity = direction * 2.2
	hostile = true
	avatar.play_combat_pose("flinch")
	if health == 0:
		_rest_left = 7.0
		_hull.disabled = true
		hostile = false
	return true

func pulse_stun(seconds: float, direction: Vector3) -> bool:
	if health <= 0:
		return false
	_strike_left = 0.0
	_stun_left = maxf(_stun_left, seconds)
	velocity.x = direction.x * 4.2
	velocity.z = direction.z * 4.2
	hostile = true
	avatar.play_combat_pose("flinch")
	return true

func tick(delta: float, opponent: CharacterBody3D, available: bool) -> bool:
	var offset := opponent.position - position
	var distance := Vector2(offset.x, offset.z).length()
	caption.visible = distance < 14.0 and health > 0
	if health <= 0:
		_rest_left -= delta
		avatar.rotation.z = lerpf(avatar.rotation.z, -1.22, minf(delta * 9.0, 1.0))
		if _rest_left <= 0.0 and opponent.position.distance_to(home) > 3.0:
			_respawn()
		return false
	_stun_left = maxf(0.0, _stun_left - delta)
	_cooldown = maxf(0.0, _cooldown - delta)
	var participate := hostile and available and distance < 12.0 and position.distance_to(home) < 13.0
	if not participate:
		hostile = false
		_strike_left = 0.0
	var target := opponent.position if participate else home
	var step := (target - position) * Vector3(1, 0, 1)
	var direction := step.normalized()
	var stop_at := 1.37 if participate else 0.30
	var speed := 2.65 if step.length() > stop_at and _strike_left <= 0.0 else 0.0
	if _stun_left > 0.0:
		velocity.x = move_toward(velocity.x, 0.0, delta * 6.0)
		velocity.z = move_toward(velocity.z, 0.0, delta * 6.0)
	else:
		velocity.x = direction.x * speed
		velocity.z = direction.z * speed
		if step.length_squared() > 0.18:
			avatar.rotation.y = lerp_angle(avatar.rotation.y, atan2(step.x, step.z), minf(delta * 12.0, 1.0))
	velocity.y = -3.0
	move_and_slide()
	if distance < 32.0:
		avatar.animate(delta, Vector2(velocity.x, velocity.z).length(), is_on_floor())
	if not participate or _stun_left > 0.0:
		return false
	if _strike_left > 0.0:
		_strike_left -= delta
		return _strike_left <= 0.0 and distance <= 1.86 and _clear_path(opponent)
	if distance <= 1.62 and _cooldown <= 0.0 and _clear_path(opponent):
		_cooldown = 1.03
		_strike_left = 0.20
		avatar.play_combat_pose("punch")
	return false

func _clear_path(opponent: CharacterBody3D) -> bool:
	if absf(opponent.position.y - position.y) > 0.95:
		return false
	var ray := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.04,
		opponent.global_position + Vector3.UP * 1.04, 1 | Car.BODY_LAYER, [get_rid(), opponent.get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _respawn() -> void:
	position = home
	velocity = Vector3.ZERO
	avatar.rotation.z = 0.0
	avatar.rotation.y = PI * 0.5
	avatar.clear_combat_pose()
	_hull.disabled = false
	health = MAX_HEALTH
