extends RefCounted
## Local loan gear and sparring records. None of this state is written to Progress.

signal record_changed

const Data := preload("res://games/cultivation/cultivation_data.gd")
const DEFAULT_LOANS: Array[String] = ["red_spear", "blade", "bamboo_flight"]
const MAX_IDLE := 3.0
const MAX_SEQUENCE := 8

class Ledger:
	var casts := 0
	var hits := 0
	var damage := 0.0
	var rows: Dictionary[String, Dictionary] = {}

	func count_cast(source: String) -> void:
		casts += 1
		_entry(source).casts += 1

	func count_hit(source: String, amount: float) -> void:
		hits += 1
		damage += amount
		var row := _entry(source)
		row.hits += 1
		row.damage += amount

	func snapshot(elapsed: float) -> Dictionary:
		return {"casts": casts, "hits": hits, "damage": damage, "elapsed": elapsed, "rows": rows.duplicate(true)}

	func _entry(source: String) -> Dictionary:
		if not rows.has(source):
			rows[source] = {"casts": 0, "hits": 0, "damage": 0.0}
		return rows[source]

var weapon_slots: Array[String] = DEFAULT_LOANS.duplicate()
var active_weapon_slot := 0
var slots: Array[String] = []
var star_form := ""
var skill_levels: Dictionary[String, int] = {}
var _weapon_loadouts: Dictionary[String, Array] = {}

var _total := Ledger.new()
var _combo := Ledger.new()
var _clock := 0.0
var _started := -1.0
var _combo_started := -1.0
var _last_event := -1.0
var _sequence: Array[String] = []

func setup(saved_star_form := "", saved_levels: Dictionary = {}) -> void:
	weapon_slots.assign(DEFAULT_LOANS)
	active_weapon_slot = 0
	_weapon_loadouts.clear()
	_load_weapon_bar()
	star_form = Data.FieldArts.normalized_form(saved_star_form)
	skill_levels.clear()
	for id: String in Data.SKILLS:
		var saved: Variant = saved_levels.get(id, 1)
		var level := clampi(saved, 1, Data.MAX_SKILL_LEVEL) if saved is int else 1
		var family: String = Data.SKILLS[id].get("family", "")
		if id == "starfall":
			level = maxi(level, 3)
		elif id == family + "_mastery" or id in Data.Equipment.signature_arts(family):
			level = maxi(level, 2)
		if level > 1:
			skill_levels[id] = level
	reset_stats()

func held_weapon() -> String:
	return weapon_slots[active_weapon_slot]

func borrow(slot: int, weapon_id: String) -> bool:
	if slot not in range(weapon_slots.size()) or not Data.Equipment.WEAPONS.has(weapon_id):
		return false
	var previous := held_weapon()
	var other := weapon_slots.find(weapon_id)
	if other >= 0 and other != slot:
		weapon_slots[other] = weapon_slots[slot]
	weapon_slots[slot] = weapon_id
	active_weapon_slot = slot
	_exchange_weapon_bar(previous)
	return true

func select_weapon(slot: int) -> bool:
	if slot not in range(weapon_slots.size()):
		return false
	var previous := held_weapon()
	active_weapon_slot = slot
	_exchange_weapon_bar(previous)
	return true

func assign_skill(slot: int, art_id: String) -> bool:
	if slot not in range(slots.size()) or (not art_id.is_empty() and not is_active_skill(art_id)):
		return false
	if slots[slot] == art_id:
		return false
	var other := slots.find(art_id) if not art_id.is_empty() else -1
	if other >= 0:
		slots[other] = slots[slot]
	slots[slot] = art_id
	return true

func is_active_skill(id: String) -> bool:
	return Data.SKILLS.has(id) and Data.SKILLS[id].effect != "passive"

func choose_star_form(id: String) -> bool:
	if not Data.FieldArts.FORMS.has(id) or id == star_form:
		return false
	star_form = id
	return true

func skill_level(id: String) -> int:
	return skill_levels.get(id, 1)

func skill_power(id: String) -> float:
	return Data.skill_level_scale(skill_level(id))

func passive_bonus(stat: String, tested_weapon: Variant = null) -> float:
	var weapon_id := held_weapon() if tested_weapon == null else str(tested_weapon)
	return Data.passive_bonus(stat, skill_levels, weapon_id)

func max_health() -> int:
	return Data.health_cap(Data.RANKS.size() - 1, skill_levels)

func tick(delta: float) -> void:
	if delta > 0.0 and is_finite(delta):
		_clock += delta

func record_cast(source: String) -> void:
	if not _valid_source(source):
		return
	_touch_combo(source, true)
	_total.count_cast(source)
	_combo.count_cast(source)
	record_changed.emit()

func record_hit(source: String, amount: float) -> void:
	if not _valid_source(source) or amount <= 0.0 or not is_finite(amount):
		return
	_touch_combo(source, false)
	_total.count_hit(source, amount)
	_combo.count_hit(source, amount)
	record_changed.emit()

func record_basic(weapon_id: String, amount: float) -> void:
	var source := "@" + weapon_id
	if not _valid_source(source) or amount <= 0.0 or not is_finite(amount):
		return
	_touch_combo(source, true)
	_total.count_cast(source)
	_combo.count_cast(source)
	_total.count_hit(source, amount)
	_combo.count_hit(source, amount)
	record_changed.emit()

func reset_stats() -> void:
	_total = Ledger.new()
	_combo = Ledger.new()
	_clock = 0.0
	_started = -1.0
	_combo_started = -1.0
	_last_event = -1.0
	_sequence.clear()
	record_changed.emit()

func snapshot() -> Dictionary:
	var result := _total.snapshot(maxf(0.0, _last_event - _started))
	var combo := _combo.snapshot(maxf(0.0, _last_event - _combo_started))
	combo.sequence = _sequence.duplicate()
	result.combo = combo
	return result

static func name_of(source: String) -> String:
	if source.begins_with("@"):
		return str(Data.Equipment.weapon(source.substr(1)).name) + " · 普攻"
	return str(Data.SKILLS.get(source, {}).get("name", source))

func _exchange_weapon_bar(previous: String) -> void:
	if previous == held_weapon():
		return
	_weapon_loadouts[previous] = slots.duplicate()
	_load_weapon_bar()

func _load_weapon_bar() -> void:
	var weapon_id := held_weapon()
	if _weapon_loadouts.has(weapon_id):
		slots.assign(_weapon_loadouts[weapon_id])
		return
	var family: String = Data.Equipment.weapon(weapon_id).family
	var signature := Data.Equipment.signature_arts(family)
	slots.assign([signature[0], "dash", signature[2], signature[1], "barrier", "seal", "restore"])
	match family:
		"spear":
			slots[0] = signature[1]
			slots[3] = signature[0]
		"flying":
			slots[0] = signature[2]
			slots[2] = "barrier"
			slots[4] = signature[0]
		"tide":
			slots[4] = "conductive_sigil"

func _touch_combo(source: String, is_cast: bool) -> void:
	if _started < 0.0:
		_started = _clock
	var fresh := _last_event < 0.0 or _clock - _last_event > MAX_IDLE
	if fresh:
		_combo = Ledger.new()
		_combo_started = _clock
		_sequence.clear()
	if fresh or is_cast:
		if _sequence.size() == MAX_SEQUENCE:
			_sequence.pop_front()
		_sequence.append(source)
	_last_event = _clock

static func _valid_source(source: String) -> bool:
	if source.begins_with("@"):
		var weapon := source.substr(1)
		return weapon.is_empty() or Data.Equipment.WEAPONS.has(weapon)
	return Data.SKILLS.has(source)
