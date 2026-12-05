extends Node3D

const Avatar := preload("res://scripts/rigged_avatar.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Wardrobe := preload("res://games/cultivation/cultivation_wardrobe_data.gd")
const Dresser := preload("res://games/cultivation/cultivation_wardrobe_dresser.gd")
const Equipment := preload("res://games/cultivation/cultivation_equipment.gd")
const WeaponView := preload("res://games/cultivation/cultivation_weapon_view.gd")
const DashView := preload("res://games/cultivation/cultivation_dash_view.gd")
const CombatPose := preload("res://games/cultivation/cultivation_combat_pose.gd")
const ProtectionView := preload("res://games/cultivation/cultivation_protection_view.gd")
const Journey := preload("res://games/cultivation/cultivation_journey_data.gd")
const FONT := preload("res://assets/ui_font.ttc")
const POSITION_RESPONSE := 12.0
const TURN_RESPONSE := 16.0
const SETTLE_DISTANCE := 0.003
const MAX_GAIT_SPEED := 6.25

var avatar: Avatar
var dresser := Dresser.new()
var name_tag: Label3D
var weapon_view: BoneAttachment3D
var protection_view: ProtectionView
var last_sequence := -1

var _profile: Dictionary = {}
var _outfit: Dictionary = {}
var _muted: Array[String] = []
var _weapon_id := ""
var _pending_configuration: Dictionary = {}
var _present := true
var _has_pose := false
var _target_position := Vector3.ZERO
var _target_facing := 0.0
var _airborne := false
var _swim_depth := 0.0
var _dashing := false
var _visual_speed := 0.0
var _combat_pose_tag := 0
var _combat_pose := CombatPose.Replica.new()

func _notification(what: int) -> void:
	if what != NOTIFICATION_POST_ENTER_TREE:
		return
	if not is_instance_valid(protection_view):
		protection_view = ProtectionView.new()
		protection_view.name = "ProtectionView"
		protection_view.predict_expiry = true
		add_child(protection_view)
	if not _pending_configuration.is_empty():
		configure(_pending_configuration.profile, _pending_configuration.outfit,
			_pending_configuration.weapon, _pending_configuration.muted)
	if _has_pose:
		_snap()
	_sync_visibility()

func configure(profile: Dictionary, outfit: Dictionary, weapon_id: String, muted: Array[String]) -> void:
	var next_profile := Profile.validate(profile)
	var next_outfit := _validated_outfit(outfit)
	var next_muted := _validated_mutes(muted)
	var next_weapon := weapon_id if Equipment.WEAPONS.has(weapon_id) else ""
	if not is_inside_tree():
		_pending_configuration = {"profile": next_profile, "outfit": next_outfit, "weapon": next_weapon, "muted": next_muted}
		return
	_pending_configuration.clear()
	var profile_changed := not is_instance_valid(avatar) or _profile != next_profile
	var previous_skeleton: Skeleton3D = avatar.skeleton if is_instance_valid(avatar) else null
	if profile_changed:
		if is_instance_valid(avatar):
			avatar.build(next_profile)
		else:
			avatar = Avatar.spawn_in_world(self, next_profile)
			avatar.enable_outdoor_fabric()
		dresser.bind(avatar, next_profile)
		_make_name_tag()
		name_tag.text = next_profile.name
	if profile_changed or _outfit != next_outfit or _muted != next_muted:
		dresser.present(next_outfit, next_muted)
	if previous_skeleton != avatar.skeleton or _weapon_id != next_weapon:
		_update_weapon(next_weapon)
	_profile = next_profile
	_outfit = next_outfit
	_muted = next_muted
	_weapon_id = next_weapon

func set_pose(point: Vector3, facing: float, sequence: int, teleport := false, airborne := false,
		dashing := false, depth := 0.0) -> void:
	if sequence <= last_sequence or not point.is_finite() or not is_finite(facing):
		return
	var snap := teleport or not _has_pose or not _present
	last_sequence = sequence
	_target_position = point
	_target_facing = wrapf(facing, -PI, PI)
	_airborne = airborne
	_dashing = dashing
	var shallow := Journey.SHALLOW_LIMIT - (0.16 if _swim_depth > 0.0 and not snap else 0.0)
	_swim_depth = depth if depth > shallow else 0.0
	_has_pose = true
	if snap and is_inside_tree():
		_snap()
		sync_protection({})
		if is_instance_valid(avatar):
			avatar.clear_combat_pose()
	_sync_visibility()

func set_present(present: bool) -> void:
	if _present == present:
		return
	_present = present
	if present and _has_pose and is_inside_tree():
		_snap()
	elif not present:
		sync_protection({})
		if is_instance_valid(avatar):
			avatar.clear_combat_pose()
	_sync_visibility()

func sync_combat_pose(row: Dictionary) -> void:
	if not _present or not _has_pose or not is_instance_valid(avatar):
		return
	var tag := int(row.get("combat_pose_tag", 0))
	if tag < _combat_pose_tag:
		return
	if tag != _combat_pose_tag:
		_combat_pose_tag = tag
		_combat_pose.reset()
		avatar.clear_combat_pose()
	_combat_pose.apply(avatar, row, global_rotation.y)

func sync_protection(row: Dictionary) -> void:
	if not is_instance_valid(protection_view):
		return
	if not _present or not _has_pose:
		row = {}
	protection_view.sync(float(row.get("ward_health", 0.0)), float(row.get("ward_left", 0.0)),
		float(row.get("guard_left", 0.0)))

func _process(delta: float) -> void:
	advance(delta)

func advance(delta: float) -> void:
	if not _present or not _has_pose or delta <= 0.0 or not is_inside_tree():
		return
	var before := global_position
	var weight := 1.0 - exp(-POSITION_RESPONSE * delta)
	var next := before.lerp(_target_position, weight)
	global_position = _target_position if next.distance_squared_to(_target_position) < SETTLE_DISTANCE * SETTLE_DISTANCE else next
	var previous_facing := global_rotation.y
	var yaw := lerp_angle(previous_facing, _target_facing, 1.0 - exp(-TURN_RESPONSE * delta))
	global_rotation.y = _target_facing if absf(angle_difference(yaw, _target_facing)) < 0.003 else yaw
	if is_instance_valid(avatar):
		var motion := global_position - before
		if _dashing:
			DashView.show_step(get_parent() as Node3D, before, global_position, Color("a9e9df"))
		var ground_speed := minf(MAX_GAIT_SPEED, Vector2(motion.x, motion.z).length() / delta)
		_visual_speed = lerpf(_visual_speed, ground_speed, weight)
		if _visual_speed < 0.02:
			_visual_speed = 0.0
		if _swim_depth > 0.0:
			avatar.animate_swim(delta, _visual_speed, _swim_depth)
		else:
			avatar.animate(delta, _visual_speed, not _airborne, motion.y / delta if _airborne else 0.0,
				angle_difference(previous_facing, global_rotation.y) / delta)

func _snap() -> void:
	global_position = _target_position
	global_rotation = Vector3(0.0, _target_facing, 0.0)
	_visual_speed = 0.0

func _sync_visibility() -> void:
	visible = _present and _has_pose
	set_process(visible)

func _update_weapon(id: String) -> void:
	if is_instance_valid(weapon_view):
		weapon_view.hide()
		weapon_view.queue_free()
	var weapon := Equipment.weapon(id)
	weapon_view = WeaponView.equip(avatar, weapon)

func _make_name_tag() -> void:
	if is_instance_valid(name_tag):
		return
	name_tag = CultivationNearbyCaption.new()
	name_tag.name = "NameTag"
	name_tag.font = FONT
	name_tag.font_size = 42
	name_tag.outline_size = 7
	name_tag.pixel_size = 0.0047
	name_tag.modulate = Color("b5eee7")
	name_tag.position = Vector3.UP * 2.43
	name_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_tag.visibility_range_end = 42.0
	add_child(name_tag)

static func _validated_outfit(outfit: Dictionary) -> Dictionary:
	var result := {}
	for slot in Wardrobe.SLOTS:
		var id: Variant = outfit.get(slot)
		if id is String and Wardrobe.ITEMS.has(id) and Wardrobe.ITEMS[id].slot == slot:
			result[slot] = id
	return result

static func _validated_mutes(muted: Array[String]) -> Array[String]:
	var result: Array[String] = []
	for id: String in Wardrobe.EFFECTS:
		if id in muted:
			result.append(id)
	return result
