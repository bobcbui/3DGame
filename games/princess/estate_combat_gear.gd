extends RefCounted
## Six starter pieces are always available. Only their equipped IDs belong
## in the character's profile. Weapon progress and appearance stay separate.
const Inventory := preload("res://scripts/space_inventory.gd")
const SAVE_KEY := "estate_combat_gear"
const SLOTS := ["ring", "top", "pants"]
const LABELS := {"ring": "戒指", "top": "上衣", "pants": "裤子"}
const OPTIONS := {
	"ring": ["dawn_ring", "spring_ring"],
	"top": ["stone_top", "tide_top"],
	"pants": ["light_pants", "wind_pants"],
}
const ITEMS := {
	"dawn_ring": {"title": "晨芒戒", "slot": "ring", "tip": "狩猎与副本直接伤害 +6%",
		"bonus": {"damage_pct": 6}},
	"spring_ring": {"title": "春泉戒", "slot": "ring", "tip": "技能治疗 +20%",
		"bonus": {"healing_pct": 20}},
	"stone_top": {"title": "岩纹护衣", "slot": "top", "tip": "受到的伤害 −10%",
		"bonus": {"reduction_pct": 10}},
	"tide_top": {"title": "潮纹外衣", "slot": "top", "tip": "受到的伤害 −5% · 技能治疗 +10%",
		"bonus": {"reduction_pct": 5, "healing_pct": 10}},
	"light_pants": {"title": "轻步长裤", "slot": "pants", "tip": "闪避消耗的耐力 −5",
		"bonus": {"dodge_cost": -5.}},
	"wind_pants": {"title": "逐风长裤", "slot": "pants", "tip": "每秒恢复的耐力 +3",
		"bonus": {"regen": 3.}},
}
const BASE := {"damage_pct": 0, "reduction_pct": 0, "healing_pct": 0, "dodge_cost": 50., "regen": 10.}

var _store: Inventory

func _init(store: Inventory) -> void:
	_store = store

func equipped(slot: String) -> String:
	var saved: Variant = _store.preference(SAVE_KEY, {})
	if not saved is Dictionary or not OPTIONS.has(slot): return ""
	var id: Variant = saved.get(slot)
	return id if id is String and id in OPTIONS[slot] else ""

func equip(slot: String, id: String) -> bool:
	if _store.storage_error != OK or not OPTIONS.has(slot): return false
	if not id.is_empty() and id not in OPTIONS[slot]: return false
	if equipped(slot) == id: return true
	var next := {}
	for key: String in SLOTS:
		var piece := id if key == slot else equipped(key)
		if not piece.is_empty(): next[key] = piece
	return _store.set_preference(SAVE_KEY, next)

func stats() -> Dictionary:
	var result := BASE.duplicate()
	for slot: String in SLOTS:
		var id := equipped(slot)
		if id.is_empty(): continue
		var bonus: Dictionary = ITEMS[id].bonus
		for key: String in bonus:
			result[key] += bonus[key]
	return result

static func _scaled(base: int, percent: int) -> int:
	return roundi(maxi(0, base) * (100 + percent) / 100.)

# The host accepts only a known ring ID, never a caller-supplied multiplier.
static func ring_damage(base: int, ring_id: Variant) -> int:
	var bonus := 0
	if ring_id is String and ring_id in OPTIONS.ring:
		bonus = int(ITEMS[ring_id].bonus.get("damage_pct", 0))
	return _scaled(base, bonus)

func damage(base: int) -> int:
	return ring_damage(base, equipped("ring"))

func taken(base: int) -> int:
	return _scaled(base, -int(stats().reduction_pct))

func healing(base: int) -> int:
	return _scaled(base, int(stats().healing_pct))
