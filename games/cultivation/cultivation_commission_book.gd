extends RefCounted

const Catalog := preload("res://games/cultivation/cultivation_commissions.gd")
const WOLF_ID := "wolf_trail"

var tracked := ""
var _accepted: Array[String] = []
var _claimed: Array[String] = []
var _wolf_step := 0

func accept(id: String) -> bool:
	if not Catalog.JOBS.has(id) or id in _accepted or id in _claimed:
		return false
	_accepted.append(id)
	return true

func select(id: String) -> bool:
	if not id.is_empty() and id not in _accepted:
		return false
	tracked = id
	return true

func status(id: String, facts: Dictionary) -> String:
	if not Catalog.JOBS.has(id):
		return ""
	if id in _claimed:
		return "claimed"
	if id not in _accepted:
		return "available"
	return "ready" if current(id, facts).is_empty() else "active"

func count(id: String, target: Dictionary, facts: Dictionary) -> int:
	if id in _claimed:
		return target.goal
	if id == WOLF_ID:
		var steps: Array = Catalog.JOBS[WOLF_ID].targets
		var index := steps.find(target)
		return int(index >= 0 and index < _wolf_step)
	var fact: Variant = facts.get(target.event, 0)
	if target.event == "learn":
		return int(fact is Dictionary and fact.has(target.id))
	var value := int(fact.get(target.get("id", ""), 0)) if fact is Dictionary else int(fact)
	return clampi(value, 0, target.goal)

func current(id: String, facts: Dictionary) -> Dictionary:
	if not Catalog.JOBS.has(id) or id in _claimed:
		return {}
	for target: Dictionary in Catalog.JOBS[id].targets:
		if count(id, target, facts) < int(target.goal):
			return target
	return {}

func last_wolf_clue() -> Dictionary:
	var steps: Array = Catalog.JOBS[WOLF_ID].targets
	if _wolf_step == 0:
		return {}
	var clue: Dictionary = steps[mini(_wolf_step - 1, steps.size() - 1)]
	return clue if clue.has("point") else clue.merged({"point":Catalog.DEN_POINT})

func wolf_target() -> Dictionary:
	var steps: Array = Catalog.JOBS[WOLF_ID].targets
	return steps[_wolf_step] if _wolf_step < steps.size() else {}

func record_wolf(event: String, detail: String) -> bool:
	if WOLF_ID not in _accepted:
		return false
	var target := wolf_target()
	if target.is_empty() or event != target.event or detail != target.id:
		return false
	_wolf_step += 1
	return true

func needs_realm_chest(realm: String, facts: Dictionary) -> bool:
	for id in _accepted:
		for target: Dictionary in Catalog.JOBS[id].targets:
			if target.event != "clear" or target.id != realm:
				continue
			if id == WOLF_ID:
				if wolf_target() == target:
					return true
			elif count(id, target, facts) < int(target.goal):
				return true
	return false

func claim(id: String, facts: Dictionary) -> Dictionary:
	if status(id, facts) != "ready":
		return {}
	_accepted.erase(id)
	_claimed.append(id)
	if tracked == id:
		tracked = ""
	return Catalog.JOBS[id]

func snapshot() -> Dictionary:
	return {"accepted": _accepted.duplicate(), "claimed": _claimed.duplicate(), "tracked": tracked, "wolf_step": _wolf_step}

func restore(raw: Variant) -> void:
	if not raw is Dictionary:
		return
	_accepted.clear()
	_claimed.clear()
	tracked = ""
	_wolf_step = 0
	var accepted: Variant = raw.get("accepted")
	var claimed: Variant = raw.get("claimed")
	for id: String in Catalog.JOBS:
		if claimed is Array and id in claimed:
			_claimed.append(id)
		elif accepted is Array and id in accepted:
			_accepted.append(id)
	var wolf_size: int = Catalog.JOBS[WOLF_ID].targets.size()
	var saved_step: Variant = raw.get("wolf_step")
	if WOLF_ID in _claimed:
		_wolf_step = wolf_size
	elif WOLF_ID in _accepted and (saved_step is int or saved_step is float) and is_finite(float(saved_step)):
		_wolf_step = int(clampf(float(saved_step), 0.0, float(wolf_size)))
	var saved_track: Variant = raw.get("tracked")
	if saved_track is String:
		select(saved_track)
