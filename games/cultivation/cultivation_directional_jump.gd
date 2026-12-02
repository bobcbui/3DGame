extends RefCounted

const DISTANCE := 4.284
const DURATION := 0.48
const HEIGHT := 0.828
const COOLDOWN := 5.0
const AIM_DEAD_ZONE := 0.18
const TERRAIN_STEP := 0.072
const FOOT_CLEARANCE := 0.035
const MAX_LEDGE := 0.26

static func plan(origin: Vector3, target: Vector3, facing: float, surface: Callable) -> Dictionary:
	if not origin.is_finite() or not target.is_finite() or not is_finite(facing) or not surface.is_valid():
		return {}
	var start := Vector2(origin.x, origin.z)
	var landing: Vector3 = surface.call(start)
	if not landing.is_finite() or absf(origin.y - landing.y) > 0.45:
		return {}
	var offset := Vector2(target.x, target.z) - start
	if offset.length_squared() > AIM_DEAD_ZONE * AIM_DEAD_ZONE:
		facing = atan2(offset.x, offset.y)
	var direction := Vector2(sin(facing), cos(facing))
	var steps := ceili(DISTANCE / TERRAIN_STEP)
	var safe_distance := 0.0
	for index in range(1, steps + 1):
		var distance := DISTANCE * float(index) / steps
		var probe: Vector3 = surface.call(start + direction * distance)
		if not _continuous(landing, probe):
			# Stop on the near side of the first obstacle or gap, even with a valid far bank.
			for refinement in 8:
				var middle := (safe_distance + distance) * 0.5
				probe = surface.call(start + direction * middle)
				if _continuous(landing, probe):
					safe_distance = middle
					landing = probe
				else:
					distance = middle
			break
		safe_distance = distance
		landing = probe
	return {"origin": origin, "landing": landing + Vector3.UP * FOOT_CLEARANCE, "facing": facing}

static func sample(origin: Vector3, landing: Vector3, remaining: float) -> Vector3:
	var t := 1.0 - clampf(remaining / DURATION, 0.0, 1.0)
	return origin.lerp(landing, t * (1.4 - 0.4 * t)) + Vector3.UP * (HEIGHT * 4.0 * t * (1.0 - t))

static func blocks_art(art: Dictionary) -> bool:
	return art.get("requires_ground", false) or art.effect in ["dash", "bamboo_gale"]

static func _continuous(from: Vector3, to: Vector3) -> bool:
	return to.is_finite() and absf(from.y - to.y) <= MAX_LEDGE
