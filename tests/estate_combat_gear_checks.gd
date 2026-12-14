extends SceneTree

const Gear := preload("res://games/princess/estate_combat_gear.gd")
const Inventory := Gear.Inventory

func _initialize() -> void:
	create_timer(8.).timeout.connect(func(): quit(1))
	run.call_deferred()

func run() -> void:
	assert(_combinations() == 27)
	assert(_invalid_data())
	assert(_persistence())
	print("ESTATE_COMBAT_GEAR_OK pieces=6 combinations=27")
	quit()

func _combinations() -> int:
	var store := Inventory.new()
	var gear := Gear.new(store)
	var before := store.snapshot()
	assert(gear.stats() == Gear.BASE and store.data == before)
	assert(Gear.SLOTS.size() == 3 and Gear.ITEMS.size() == 6)
	for slot: String in Gear.SLOTS:
		assert(not Gear.LABELS[slot].is_empty() and gear.equipped(slot).is_empty())
		var options: Array = Gear.OPTIONS[slot]
		assert(options.size() == 2 and options[0] != options[1])
		for id: String in options:
			var entry: Dictionary = Gear.ITEMS[id]
			assert(entry.slot == slot and not entry.tip.is_empty() and not entry.title.is_empty())
	var checked := 0
	for ring: String in ["", "dawn_ring", "spring_ring"]:
		for top: String in ["", "stone_top", "tide_top"]:
			for pants: String in ["", "light_pants", "wind_pants"]:
				assert(gear.equip("ring", ring) and gear.equip("top", top) and gear.equip("pants", pants))
				var recovery := (20 if ring == "spring_ring" else 0) + (10 if top == "tide_top" else 0)
				var stats := gear.stats()
				assert(stats.damage_pct == (6 if ring == "dawn_ring" else 0))
				assert(stats.healing_pct == recovery)
				assert(stats.reduction_pct == {"": 0, "stone_top": 10, "tide_top": 5}[top])
				assert(stats.dodge_cost == (45. if pants == "light_pants" else 50.))
				assert(stats.regen == (13. if pants == "wind_pants" else 10.))
				assert(gear.damage(34) == (36 if ring == "dawn_ring" else 34))
				assert(gear.damage(57) == Gear.ring_damage(57, ring))
				assert(gear.taken(24) == {"": 24, "stone_top": 22, "tide_top": 23}[top])
				assert(gear.healing(45) == {0: 45, 10: 50, 20: 54, 30: 59}[recovery])
				assert(gear.healing(0) == 0 and gear.taken(0) == 0 and gear.damage(0) == 0)
				checked += 1
	return checked

func _invalid_data() -> bool:
	var store := Inventory.new()
	var gear := Gear.new(store)
	for payload in [null, 8, "dawn_ring", ["stone_top"], {"ring": ["dawn_ring"], "pants": "sword", "top": "spring_ring"}]:
		assert(store.set_preference(Gear.SAVE_KEY, payload))
		assert(gear.stats() == Gear.BASE)
		assert(Gear.ring_damage(100, payload) == (106 if payload is String else 100))
	for forged in ["", "stone_top", "dawn_ring:999", {"damage_pct": 500}, true, -1]:
		assert(Gear.ring_damage(100, forged) == 100)
	assert(store.set_preference(Gear.SAVE_KEY, {"ring": "dawn_ring", "top": "wind_pants", "damage_pct": 900}))
	gear.stats().clear()
	assert(gear.damage(100) == 106 and gear.stats().dodge_cost == 50.)
	var snapshot := store.snapshot()
	assert(not gear.equip("weapon", "sword") and not gear.equip("", ""))
	assert(not gear.equip("ring", "stone_top") and not gear.equip("top", "unknown"))
	store.path = "user://%s/missing.json" % Inventory.make_id()
	assert(not gear.equip("top", "stone_top") and not gear.equip("ring", ""))
	assert(gear.equipped("ring") == "dawn_ring" and store.data == snapshot)
	return true

func _persistence() -> bool:
	var profile := "user://combat_gear_%s.json" % Inventory.make_id()
	var old := Inventory.new(profile)
	assert(old.set_preference("gear_level_staff", 3))
	assert(old.set_preference("gear_finish_staff", "lake"))
	assert(old.set_preference("star_crystals", 7))
	assert(old.set_preference("estate_crafting", {"items": {"fruit": 3}}))
	# Compare deserialized profiles on both sides of the gear changes.
	var before := Inventory.new(profile).snapshot()
	var gear := Gear.new(Inventory.new(profile))
	assert(gear.stats() == Gear.BASE)
	assert(gear.equip("ring", "spring_ring") and gear.equip("top", "tide_top"))
	assert(gear.equip("pants", "light_pants"))
	var restored := Gear.new(Inventory.new(profile))
	assert(restored.healing(22) == 29 and restored.stats().dodge_cost == 45.)
	assert(restored.equip("top", "") and restored.equip("ring", "dawn_ring"))
	var reloaded := Inventory.new(profile)
	gear = Gear.new(reloaded)
	assert(gear.equipped("top").is_empty() and gear.equipped("pants") == "light_pants")
	assert(gear.damage(100) == 106 and gear.healing(22) == 22 and gear.taken(24) == 24)
	var after := reloaded.snapshot()
	after.settings.erase(Gear.SAVE_KEY)
	assert(after == before)
	assert(DirAccess.remove_absolute(reloaded.path) == OK)
	return true
