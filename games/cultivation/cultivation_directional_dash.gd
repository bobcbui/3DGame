extends RefCounted

const WeaponArts := preload("res://games/cultivation/cultivation_weapon_arts.gd")
const TERRAIN_STEP := 0.09
const MAX_LEDGE := 0.23
const FOOT_CLEARANCE := 0.035

static func step(origin: Vector3, direction: Vector3, distance: float, surface: Callable) -> Dictionary:
	if not origin.is_finite() or not direction.is_finite() or not is_finite(distance) \
			or distance <= 0.0 or not surface.is_valid():
		return {"point": origin, "blocked": true}
	var axis := Vector2(direction.x, direction.z).normalized()
	var ground: Vector3 = surface.call(Vector2(origin.x, origin.z))
	if axis.is_zero_approx() or not ground.is_finite() or absf(ground.y - origin.y) > 0.45:
		return {"point": origin, "blocked": true}
	var target := origin + Vector3(axis.x, 0.0, axis.y) * distance
	var point := WeaponArts.pull_toward(ground, target, distance, surface, Callable(), TERRAIN_STEP, MAX_LEDGE)
	var reached := Vector2(point.x, point.z).distance_to(Vector2(target.x, target.z)) <= 0.001
	if Vector2(point.x, point.z).is_equal_approx(Vector2(origin.x, origin.z)):
		return {"point": origin, "blocked": not reached}
	return {"point": point + Vector3.UP * FOOT_CLEARANCE, "blocked": not reached}
