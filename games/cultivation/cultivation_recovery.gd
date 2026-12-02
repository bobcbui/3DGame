extends RefCounted

const COMBAT_REST := 6.0
const HEAL_PER_SEC := 4.5

static func remaining(wait: float, delta: float) -> float:
	return maxf(0.0, wait - maxf(0.0, delta))

static func heal(health: float, cap: float, wait_before: float, delta: float) -> float:
	if health <= 0.0 or health >= cap:
		return health
	var eligible_time := maxf(0.0, delta - maxf(0.0, wait_before))
	return minf(cap, health + eligible_time * HEAL_PER_SEC)

static func offensive(art: Dictionary) -> bool:
	return float(art.get("damage", 0.0)) > 0.0 and art.get("effect") != "counter"
