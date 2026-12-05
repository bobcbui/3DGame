extends RefCounted
## Presentation types for confirmed attacks and casts.

const Motion := preload("res://scripts/character_combat_motion.gd")
const DURATIONS := Motion.DURATIONS

static func basic(weapon_family: String) -> String:
	match weapon_family:
		"staff":
			return "lantern"
		"firearm":
			return "finch"
		"spear":
			return "thrust"
		"saber":
			return "heavy"
		_:
			return "slash"

static func has_sword_wave(weapon_family: String) -> bool:
	return weapon_family in ["talisman", "flying", "saber", "tide"]

static func swing_facing(facing: float, aim: float) -> float:
	return facing + clampf(angle_difference(facing, aim), -Motion.MAX_HEADING, Motion.MAX_HEADING)

static func art(art_data: Dictionary) -> String:
	if art_data.has("trigger"):
		return ""
	match art_data.get("effect", ""):
		"", "passive", "dash", "shadowstep":
			return ""
		"guard", "ward", "counter":
			return "guard"
		"spear_hook", "spear_thrust", "sun_lance":
			return "thrust"
		"mountain_quake", "mountain_cleave", "earth_verdict":
			return "heavy"
		"willow_flurry", "willow_retreat", "tide_blade", "bamboo_gale":
			return "slash"
		_:
			return "cast"

static func facing(origin: Vector3, target: Vector3, fallback: float) -> float:
	if target.is_finite():
		var planar := Vector2(target.x - origin.x, target.z - origin.z)
		if not planar.is_zero_approx():
			return atan2(planar.x, planar.y)
	return fallback

static func duration(kind: String) -> float:
	return float(DURATIONS.get(kind, 0.0))

class Replica:
	var _seen_id := 0
	var _active := false

	func reset() -> void:
		_seen_id = 0
		_active = false

	func apply(avatar, row: Dictionary, view_facing: float) -> void:
		var id := int(row.get("combat_pose_id", 0))
		if id <= 0 or id < _seen_id:
			return
		var left := float(row.get("combat_pose_left", 0.0))
		if left <= 0.0:
			_seen_id = id
			if _active:
				avatar.clear_combat_pose()
				_active = false
			return
		if id == _seen_id:
			return
		_seen_id = id
		var kind := str(row.get("combat_pose_kind", ""))
		var facing := float(row.get("combat_pose_facing", view_facing))
		if DURATIONS.has(kind) and is_finite(facing) and is_finite(left):
			avatar.play_combat_pose(kind, left, angle_difference(view_facing, facing))
			_active = true
