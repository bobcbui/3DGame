extends RefCounted

const Chapters := preload("res://games/cultivation/cultivation_chapters.gd")

var tracked := ""
var hunt_defeats := 0
var _records: Dictionary[String, Dictionary] = {}

func current(id := "") -> Dictionary:
	if id.is_empty():
		id = tracked
	if not Chapters.CHAPTERS.has(id):
		return {}
	var steps: Array = Chapters.CHAPTERS[id].steps
	var step := step_index(id)
	return steps[step] if step < steps.size() else {}

func step_index(id: String) -> int:
	return _records.get(id, {}).get("step", 0)

func step_count(id: String) -> int:
	return _records.get(id, {}).get("count", 0)

func is_claimed(id: String) -> bool:
	return _records.get(id, {}).get("claimed", false)

func select(id: String) -> bool:
	if not id.is_empty() and (not Chapters.CHAPTERS.has(id) or is_claimed(id)):
		return false
	tracked = id
	return true

func matches(event: String, site: String) -> bool:
	var target := current()
	return not target.is_empty() and target.event == event and target.site == site

func record(event: String, site: String) -> Dictionary:
	if not matches(event, site):
		return {}
	var target := current()
	var step := step_index(tracked)
	var count := step_count(tracked) + 1
	var advanced := count >= Chapters.goal(target)
	if event == "hunt":
		hunt_defeats += 1
	_records[tracked] = {"step": step + int(advanced), "count": 0 if advanced else count, "claimed": false}
	return {"advanced": advanced, "reveal": target.reveal if advanced else ""}

func claim(id: String) -> Dictionary:
	if not Chapters.CHAPTERS.has(id) or is_claimed(id) or not current(id).is_empty():
		return {}
	_records[id]["claimed"] = true
	if tracked == id:
		tracked = ""
	return Chapters.CHAPTERS[id]

func snapshot() -> Dictionary:
	return {"tracked": tracked, "records": _records.duplicate(true)}

func restore(snapshot_data: Variant) -> void:
	if not snapshot_data is Dictionary:
		return
	_records.clear()
	tracked = ""
	hunt_defeats = 0
	var records: Variant = snapshot_data.get("records")
	if records is Dictionary:
		for id: String in Chapters.CHAPTERS:
			var record_data: Variant = records.get(id)
			if not record_data is Dictionary:
				continue
			var steps: Array = Chapters.CHAPTERS[id].steps
			var step := _bounded_int(record_data.get("step"), steps.size())
			var count := _bounded_int(record_data.get("count"), Chapters.goal(steps[step]) - 1) if step < steps.size() else 0
			for index in step:
				if steps[index].event == "hunt":
					hunt_defeats += Chapters.goal(steps[index])
			if step < steps.size() and steps[step].event == "hunt":
				hunt_defeats += count
			_records[id] = {"step": step, "count": count, "claimed": step == steps.size() and record_data.get("claimed") == true}
	var saved_track: Variant = snapshot_data.get("tracked")
	if saved_track is String:
		select(saved_track)

func _bounded_int(value: Variant, maximum: int) -> int:
	if (value is int or value is float) and is_finite(float(value)):
		return int(clampf(float(value), 0.0, float(maximum)))
	return 0
