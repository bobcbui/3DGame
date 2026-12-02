extends RefCounted

const Data := preload("res://games/cultivation/cultivation_wish_data.gd")
const LIMIT := 1000000000

var _tokens: Dictionary[String, int] = {}
var _targets: Dictionary[String, String] = {}
var _opened: Dictionary[String, int] = {}

func balance(realm: String) -> int:
	return _tokens.get(realm, 0)

func target(realm: String) -> String:
	return _targets.get(realm, "")

func opened(realm: String) -> int:
	return _opened.get(realm, 0)

func select(realm: String, id: String, items: Dictionary) -> bool:
	if not Data.TOKEN_NAMES.has(realm) or id == target(realm):
		return false
	if id.is_empty():
		_targets.erase(realm)
		return true
	if id not in Data.choices(realm) or int(items.get(id, 0)) > 0:
		return false
	_targets[realm] = id
	return true

func redeem(realm: String, items: Dictionary) -> String:
	var id := target(realm)
	if id.is_empty() or int(items.get(id, 0)) > 0:
		return ""
	var cost := Data.cost(id)
	var remaining := balance(realm) - cost
	if remaining < 0:
		return ""
	if remaining == 0:
		_tokens.erase(realm)
	else:
		_tokens[realm] = remaining
	_targets.erase(realm)
	return id

func award(realm: String, chest_seed: int, items: Dictionary) -> Dictionary:
	var id := Data.roll(realm, target(realm), chest_seed)
	if id.is_empty():
		return {}
	_tokens[realm] = mini(balance(realm) + 1, LIMIT)
	_opened[realm] = mini(opened(realm) + 1, LIMIT)
	if target(realm) == id:
		_targets.erase(realm)
	var duplicate := int(items.get(id, 0)) > 0
	return {"item": id, "duplicate": duplicate, "stones": Data.duplicate_stones(id) if duplicate else 0}

func snapshot() -> Dictionary:
	return {"tokens": _tokens.duplicate(), "targets": _targets.duplicate(), "opened": _opened.duplicate()}

func restore(raw: Variant, items: Dictionary) -> void:
	_tokens.clear()
	_targets.clear()
	_opened.clear()
	if not raw is Dictionary:
		return
	_restore_counts(raw.get("tokens"), _tokens)
	_restore_counts(raw.get("opened"), _opened)
	var targets: Variant = raw.get("targets")
	if targets is Dictionary:
		for realm: String in Data.TOKEN_NAMES:
			var id: Variant = targets.get(realm)
			if id is String:
				select(realm, id, items)

func _restore_counts(raw: Variant, counters: Dictionary[String, int]) -> void:
	if not raw is Dictionary:
		return
	for realm: String in Data.TOKEN_NAMES:
		var saved: Variant = raw.get(realm, 0)
		if (saved is int or saved is float) and is_finite(float(saved)):
			var amount := int(clampf(float(saved), 0.0, float(LIMIT)))
			if amount > 0 and float(saved) == floorf(float(saved)):
				counters[realm] = amount
