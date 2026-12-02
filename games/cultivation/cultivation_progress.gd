extends RefCounted

const Data := preload("res://games/cultivation/cultivation_data.gd")
const Profile := preload("res://scripts/character_profile.gd")
const ChapterBook := preload("res://games/cultivation/cultivation_chapter_book.gd")
const StationBook := preload("res://games/cultivation/cultivation_station_book.gd")
const CommissionBook := preload("res://games/cultivation/cultivation_commission_book.gd")
const WishBook := preload("res://games/cultivation/cultivation_wish_book.gd")
const Recovery := preload("res://games/cultivation/cultivation_recovery.gd")
const DirectionalJump := preload("res://games/cultivation/cultivation_directional_jump.gd")
const FORMAT := "morph-cultivation"
const SAVE_VERSION := 22
const LEGACY_SLOT_COUNT := 3
const STARTING_SKILL_POINTS := Data.STARTING_SKILL_POINTS
const SKILL_POINTS_PER_RANK := Data.SKILL_POINTS_PER_RANK

var path: String
var stage := Data.Quest.ARRIVAL
var gathered: Array[int] = []
var items := _starting_items()
var _weapon_purchases: Dictionary[String, int] = {}
var slots: Array[String] = ["dash", "barrier", "", "spark", "restore", "seal", ""]
var skill_levels: Dictionary[String, int] = {}
var star_form := ""
var weapon_runes: Dictionary[String, String] = {}
var weapon_art_loadouts: Dictionary[String, Array] = {}
var weapon_slots: Array[String] = ["", "", ""]
var medicine_slots: Array[String] = ["pill", "", ""]
var active_weapon_slot := -1
var practice_best_ms := 0
var xp := 0
var spirit_stones := 0
var realm_clears: Dictionary = {}
var oath_clears: Dictionary[String, Dictionary] = {}
var equipped_mantle := ""
var wish_outfits: Dictionary[String, String] = {}
var wardrobe_presets: Dictionary[int, Dictionary] = {}
var wardrobe_muted: Array[String] = []
var wish_book := WishBook.new()
var pine_results := 0
var waypoint_claims: Array[String] = []
var road_rewarded := false
var ferry_story_heard := false
var journey_checkpoint: Dictionary = {}
var travel_marker := ""
var travel_marker_point := Vector2.INF
var chapter_book := ChapterBook.new()
var station_book := StationBook.new()
var commission_book := CommissionBook.new()
var field_rubbings: Array[String] = []
var regions_seen: Array[String] = []
var courier_pending := false
var deliveries := 0
var defeated := 0
var bounty_start := -1

func _init(save_path: String = "") -> void:
	path = save_path
	if path.is_empty():
		return
	var record := Profile.read_record(path)
	if record.get("format") != FORMAT:
		return
	var version := int(record.get("version", 1))
	var saved_stage := int(record.get("stage", 0))
	if version < 3:
		# The old learn/enter steps no longer gate the trial.
		var stages := [Data.Quest.ARRIVAL, Data.Quest.DEWDROPS, Data.Quest.REPORT,
			Data.Quest.TRIAL, Data.Quest.TRIAL, Data.Quest.TRIAL, Data.Quest.RETURN, Data.Quest.COMPLETE]
		stage = stages[clampi(saved_stage, 0, stages.size() - 1)]
	else:
		stage = clampi(saved_stage, Data.Quest.ARRIVAL, Data.Quest.COMPLETE)
	var claimed: Variant = record.get("gathered", [])
	if claimed is Array:
		for value in claimed:
			if (value is int or value is float) and int(value) in range(Data.HERBS.size()) and int(value) not in gathered:
				gathered.append(int(value))
	var stored: Variant = record.get("items", {})
	if stored is Dictionary:
		for id in Data.ITEMS:
			if id in Data.Wardrobe.STARTER:
				continue
			var count: Variant = stored.get(id, 0)
			if (count is int or count is float) and count > 0:
				items[id] = int(count)
			else:
				items.erase(id)
	_restore_weapon_purchases(record.get("weapon_purchases"), version < 21)
	if version < 4:
		if bool(record.get("sword_equipped", false)) and count("blade") > 0:
			weapon_slots[0] = "blade"
			active_weapon_slot = 0
	else:
		_copy_loadout(record.get("weapon_slots"), weapon_slots, true)
		_copy_loadout(record.get("medicine_slots"), medicine_slots, false)
		active_weapon_slot = clampi(int(record.get("active_weapon_slot", -1)), -1, weapon_slots.size() - 1)
		if held_weapon().is_empty():
			active_weapon_slot = -1
	practice_best_ms = maxi(0, int(record.get("practice_best_ms", 0)))
	xp = maxi(0, int(record.get("xp", 0)))
	spirit_stones = maxi(0, int(record.get("spirit_stones", 0)))
	var cleared: Variant = record.get("realm_clears", {})
	if cleared is Dictionary:
		for id in cleared:
			var wins: Variant = cleared[id]
			if id is String and (wins is int or wins is float) and wins >= 1:
				realm_clears[id] = int(wins)
	if version < 3 and stage >= Data.Quest.RETURN:
		realm_clears["trial"] = 1
	if version < 4:
		for realm_id: String in Data.WEAPON_REWARD_REALMS:
			if realm_clears.has(realm_id):
				items[Data.first_clear_weapon(realm_id)] = 1
		if realm_clears.size() >= 5:
			items["pine_ember"] = 1
		for wins in realm_clears.values():
			if wins >= 2:
				items["cliff_guard"] = 1
				break
	_restore_oaths(record.get("oath_clears"))
	var saved_mantle := str(record.get("equipped_mantle", ""))
	if Data.MANTLES.has(saved_mantle) and count(saved_mantle) > 0:
		equipped_mantle = saved_mantle
	_restore_wardrobe(record.get("wish_outfits"), record.get("wardrobe_presets"), record.get("wardrobe_muted"))
	wish_book.restore(record.get("wish_book"), items)
	var saved_pine: Variant = record.get("pine_results")
	if (saved_pine is int or saved_pine is float) and is_finite(float(saved_pine)):
		var flags := int(saved_pine)
		if flags == saved_pine and flags in range((Data.PINE_RESCUED | Data.PINE_CARGO) + 1):
			pine_results = flags
	var saved_claims: Variant = record.get("waypoint_claims")
	if saved_claims is Array:
		for id in saved_claims:
			if id is String and Data.Waypoints.SITES.has(id) and Data.Waypoints.SITES[id].activity in ["rubbing", "gather"] and id not in waypoint_claims:
				waypoint_claims.append(id)
	road_rewarded = record.get("road_rewarded", false) == true
	ferry_story_heard = record.get("ferry_story_heard", false) == true
	var marker: Variant = record.get("travel_marker")
	if marker is String and not Data.site(marker).is_empty():
		travel_marker = marker
	else:
		travel_marker_point = _bounded_world_point(record.get("travel_marker_point"))
	chapter_book.restore(record.get("chapter_book"))
	station_book.restore(record.get("station_book"))
	if version < 22:
		# Legacy chapter guardians were separate encounters from the world patrols.
		station_book.foes_defeated += chapter_book.hunt_defeats
	commission_book.restore(record.get("commission_book"))
	# Named manuals follow their settlement records, including on older saves.
	for manual: String in Data.READING_MANUALS:
		var source: Dictionary = Data.READING_MANUALS[manual]
		var source_settled := chapter_book.is_claimed(source.chapter) if source.has("chapter") \
			else commission_book.status(source.job, {}) == "claimed"
		if source_settled:
			items[manual] = 1
		else:
			items.erase(manual)
	var rubbings: Variant = record.get("field_rubbings")
	if rubbings is Array:
		for id in rubbings:
			if id is String and id in Data.Stations.RUBBINGS and id not in field_rubbings:
				field_rubbings.append(id)
	if version < 12:
		for id in waypoint_claims:
			if Data.Waypoints.SITES[id].activity == "rubbing" and id in Data.Stations.RUBBINGS and id not in field_rubbings:
				field_rubbings.append(id)
		if count("rubbing") > 0 and "archive" not in field_rubbings:
			field_rubbings.append("archive")
	var visited: Variant = record.get("regions_seen", [])
	if visited is Array:
		for id in visited:
			if id is String and id not in regions_seen:
				regions_seen.append(id)
	courier_pending = bool(record.get("courier_pending", false))
	deliveries = maxi(0, int(record.get("deliveries", 0)))
	defeated = maxi(0, int(record.get("defeated", 0)))
	bounty_start = clampi(int(record.get("bounty_start", -1)), -1, defeated)
	var saved_slots: Variant = record.get("slots", [])
	if saved_slots is Array and saved_slots.size() in [LEGACY_SLOT_COUNT, slots.size()]:
		# Keep the same numbered bindings in saves that predate the Q/E/R slots.
		var offset := Data.SKILL_KEYS.find(KEY_1) if saved_slots.size() == LEGACY_SLOT_COUNT else 0
		slots.fill("")
		for i in saved_slots.size():
			var id := str(saved_slots[i])
			if is_active_skill(id) and id not in slots:
				slots[offset + i] = id
	_restore_skill_levels(record.get("skill_levels"))
	star_form = Data.FieldArts.normalized_form(record.get("star_form"))
	_restore_weapon_runes(record.get("weapon_runes"))
	_restore_weapon_art_loadouts(record.get("weapon_art_loadouts"))
	var saved_journey: Variant = record.get("journey_checkpoint")
	if version >= 19 and saved_journey is Dictionary:
		if version < 20:
			var previous_cap := int(Data.RANKS[rank_index()].health)
			if record.get("passive_art") == "rooted_breath":
				previous_cap += roundi(float(Data.SKILLS.rooted_breath.bonus) * skill_power("rooted_breath"))
			var previous_health := _journey_number(saved_journey.get("health"), 1.0, previous_cap, previous_cap)
			saved_journey = saved_journey.duplicate()
			saved_journey["health"] = previous_health * max_health() / previous_cap
		journey_checkpoint = _normalize_journey_checkpoint(saved_journey)

func save() -> Error:
	if path.is_empty():
		return OK
	var record := {
		"format": FORMAT, "version": SAVE_VERSION, "stage": stage, "gathered": gathered,
		"items": items, "slots": slots, "weapon_slots": weapon_slots, "medicine_slots": medicine_slots,
		"weapon_purchases": _weapon_purchases.keys(),
		"skill_levels": skill_levels, "star_form": star_form, "weapon_runes": weapon_runes,
		"weapon_art_loadouts": _stored_weapon_art_loadouts(),
		"active_weapon_slot": active_weapon_slot, "practice_best_ms": practice_best_ms,
		"xp": xp, "spirit_stones": spirit_stones, "realm_clears": realm_clears,
		"oath_clears": oath_clears, "equipped_mantle": equipped_mantle,
		"wish_book": wish_book.snapshot(), "wish_outfits": wish_outfits,
		"wardrobe_presets": wardrobe_presets, "wardrobe_muted": wardrobe_muted,
		"pine_results": pine_results, "waypoint_claims": waypoint_claims,
		"road_rewarded": road_rewarded, "ferry_story_heard": ferry_story_heard, "travel_marker": travel_marker,
		"journey_checkpoint": _encode_journey_checkpoint(),
		"chapter_book": chapter_book.snapshot(),
		"station_book": station_book.snapshot(), "field_rubbings": field_rubbings,
		"commission_book": commission_book.snapshot(),
		"regions_seen": regions_seen, "courier_pending": courier_pending, "deliveries": deliveries,
		"defeated": defeated, "bounty_start": bounty_start,
	}
	if travel_marker.is_empty() and _bounded_world_point(travel_marker_point).is_finite():
		record["travel_marker_point"] = [travel_marker_point.x, travel_marker_point.y]
	return Profile.write_record(record, path)

func set_travel_marker(site_id: String, point := Vector2.INF) -> bool:
	if not site_id.is_empty():
		if Data.site(site_id).is_empty():
			return false
		point = Vector2.INF
	elif point != Vector2.INF and not _bounded_world_point(point).is_finite():
		return false
	if travel_marker == site_id and travel_marker_point == point:
		return false
	travel_marker = site_id
	travel_marker_point = point
	return true

func marker_position() -> Vector2:
	return travel_marker_point if travel_marker.is_empty() else Data.site(travel_marker).get("point", Vector2.INF)

func set_journey_checkpoint(raw: Dictionary) -> bool:
	var checkpoint := _normalize_journey_checkpoint(raw)
	if checkpoint == journey_checkpoint or (checkpoint.is_empty() and not raw.is_empty()):
		return false
	journey_checkpoint = checkpoint
	return true

func _normalize_journey_checkpoint(raw: Dictionary) -> Dictionary:
	var point := _bounded_world_point(raw.get("point"))
	if not point.is_finite():
		return {}
	var health_cap := float(max_health())
	var facing: Variant = raw.get("facing")
	var cooldowns: Dictionary[String, float] = {}
	var raw_cooldowns: Variant = raw.get("cooldowns")
	if raw_cooldowns is Dictionary:
		for id: Variant in raw_cooldowns:
			if not id is String or not Data.SKILLS.has(id):
				continue
			var limit := float(Data.SKILLS[id].get("cooldown", 0.0))
			var left := _journey_number(raw_cooldowns[id], 0.0, limit, 0.0)
			if left > 0.0:
				cooldowns[id] = left
	return {
		"point": point,
		"facing": wrapf(float(facing), -PI, PI) if _finite_journey_number(facing) else 0.0,
		"health": _journey_number(raw.get("health"), 1.0, health_cap, health_cap),
		"qi": _journey_number(raw.get("qi"), 0.0, 100.0, 100.0),
		"cooldowns": cooldowns,
		"basic_cooldown": _journey_number(raw.get("basic_cooldown"), 0.0, _max_basic_cooldown(), 0.0),
		"medicine_cooldown": _journey_number(raw.get("medicine_cooldown"), 0.0, Data.Equipment.MEDICINE_COOLDOWN, 0.0),
		"jump_cooldown": _journey_number(raw.get("jump_cooldown"), 0.0, DirectionalJump.COOLDOWN, 0.0),
		"recovery_left": _journey_number(raw.get("recovery_left"), 0.0, Recovery.COMBAT_REST, 0.0),
	}

func _encode_journey_checkpoint() -> Dictionary:
	var record := _normalize_journey_checkpoint(journey_checkpoint)
	if not record.is_empty():
		var point: Vector2 = record.point
		record.point = [point.x, point.y]
	return record

static func _bounded_world_point(raw: Variant) -> Vector2:
	var point := Vector2.INF
	if raw is Vector2:
		point = raw
	elif raw is Array and raw.size() == 2 and _finite_journey_number(raw[0]) and _finite_journey_number(raw[1]):
		var x := float(raw[0])
		var z := float(raw[1])
		if maxf(absf(x), absf(z)) <= Data.MAP_LIMIT:
			point = Vector2(x, z)
	if not point.is_finite() or maxf(absf(point.x), absf(point.y)) > Data.MAP_LIMIT:
		return Vector2.INF
	return point

static func _journey_number(value: Variant, lowest: float, highest: float, fallback: float) -> float:
	return clampf(float(value), lowest, highest) if _finite_journey_number(value) else fallback

static func _finite_journey_number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))

static func _max_basic_cooldown() -> float:
	var limit := float(Data.Equipment.UNARMED.interval)
	for weapon: Dictionary in Data.Equipment.WEAPONS.values():
		limit = maxf(limit, float(weapon.interval))
	return limit

static func _starting_items() -> Dictionary:
	var inventory := {"pill": 2}
	for id: String in Data.Wardrobe.STARTER:
		inventory[id] = 1
	return inventory

func wardrobe_outfit() -> Dictionary:
	var outfit: Dictionary = wish_outfits.duplicate()
	if not equipped_mantle.is_empty():
		outfit["back"] = equipped_mantle
	return outfit

func wear_outfit(outfit: Dictionary) -> bool:
	var clean := _owned_outfit(outfit)
	if clean.size() != outfit.size() or clean == wardrobe_outfit():
		return false
	_set_outfit(clean)
	return true

func save_outfit(index: int, caption: String, outfit: Dictionary) -> bool:
	var name := Profile.clean_name(caption).left(12)
	var clean := _owned_outfit(outfit)
	if index < 0 or index >= Data.Wardrobe.PRESET_SLOTS or name.is_empty() or clean.size() != outfit.size():
		return false
	wardrobe_presets[index] = {"name": name, "outfit": clean}
	return true

func set_wardrobe_effect(id: String, enabled: bool) -> bool:
	if not Data.Wardrobe.EFFECTS.has(id) or count(id) == 0 or enabled == (id not in wardrobe_muted):
		return false
	if enabled:
		wardrobe_muted.erase(id)
	else:
		wardrobe_muted.append(id)
	return true

func _restore_wardrobe(raw_outfit: Variant, raw_presets: Variant, raw_muted: Variant) -> void:
	var outfit := _owned_outfit(raw_outfit)
	if not outfit.has("back") and not equipped_mantle.is_empty():
		outfit["back"] = equipped_mantle
	_set_outfit(outfit)
	if raw_presets is Dictionary:
		for index in Data.Wardrobe.PRESET_SLOTS:
			var preset: Variant = raw_presets.get(str(index), raw_presets.get(index))
			if preset is Dictionary and preset.get("name") is String and preset.get("outfit") is Dictionary:
				save_outfit(index, preset.name, _owned_outfit(preset.outfit))
	if raw_muted is Array:
		for id: String in Data.Wardrobe.EFFECTS:
			if id in raw_muted:
				wardrobe_muted.append(id)

func _owned_outfit(raw: Variant) -> Dictionary[String, String]:
	var outfit: Dictionary[String, String] = {}
	if raw is Dictionary:
		for slot: String in Data.Wardrobe.SLOTS:
			var id: Variant = raw.get(slot)
			if id is String and Data.Wardrobe.ITEMS.has(id) and Data.Wardrobe.ITEMS[id].slot == slot and count(id) > 0:
				outfit[slot] = id
	return outfit

func _set_outfit(outfit: Dictionary[String, String]) -> void:
	wish_outfits = outfit
	equipped_mantle = ""
	var back: String = outfit.get("back", "")
	if Data.MANTLES.has(back):
		equipped_mantle = back
		wish_outfits.erase("back")

func commission_facts() -> Dictionary:
	return {"buy": _weapon_purchases, "learn": Data.SKILLS, "clear": realm_clears, "delivery": deliveries + station_book.deliveries,
		"defeat": defeated + station_book.foes_defeated,
		"rubbing": field_rubbings.size(), "bounty": station_book.bounties}

func record_weapon_purchase(id: String) -> void:
	if id in Data.Equipment.SHOP_WEAPONS:
		_weapon_purchases[id] = 1

func _restore_weapon_purchases(raw: Variant, legacy: bool) -> void:
	var saved: Array = raw if raw is Array else []
	for id: String in Data.Equipment.SHOP_WEAPONS:
		# Old saves counted owned stock toward purchase objectives.
		if (legacy and count(id) > 0) or id in saved:
			record_weapon_purchase(id)

func commission_destination(id: String) -> Vector2:
	var target := commission_book.current(id, commission_facts())
	if target.has("point"):
		return target.point
	var site := commission_site(target)
	if Data.Stations.CAMPS.has(site):
		return Data.Stations.CAMPS[site].point
	return Data.site(site).get("point", Vector2.INF)

func commission_site(target: Dictionary) -> String:
	match target.get("event", ""):
		"delivery":
			if not station_book.delivery_target.is_empty():
				return station_book.delivery_target
			if count("letter") > 0:
				return "marsh"
		"bounty":
			var order := station_book.bounty_target()
			if not order.is_empty():
				return order
	return target.get("site", "")

func count(id: String) -> int:
	return int(items.get(id, 0))

func adjust(id: String, amount: int) -> void:
	var total := count(id) + amount
	if total > 0:
		items[id] = total
	else:
		items.erase(id)
		weapon_runes.erase(id)
		weapon_art_loadouts.erase(id)

func weapon_rune(weapon_id: String) -> String:
	return weapon_runes.get(weapon_id, "") if count(weapon_id) > 0 else ""

func set_weapon_rune(weapon_id: String, rune: String) -> bool:
	if not Data.Equipment.accepts_tide_rune(weapon_id) or count(weapon_id) == 0 \
			or not Data.FieldArts.TIDE_RUNES.has(rune) or weapon_rune(weapon_id) == rune:
		return false
	if rune.is_empty():
		weapon_runes.erase(weapon_id)
	else:
		weapon_runes[weapon_id] = rune
	return true

func _restore_weapon_runes(raw: Variant) -> void:
	if not raw is Dictionary:
		return
	for id: Variant in raw:
		if id is String and raw[id] is String:
			set_weapon_rune(id, raw[id])

func _restore_oaths(raw: Variant) -> void:
	if not raw is Dictionary:
		return
	for realm_id: String in Data.REALM_REWARD_ORDER:
		var saved_rules: Variant = raw.get(realm_id)
		if not saved_rules is Dictionary:
			continue
		var rules := {}
		for id: String in Data.OATHS:
			var wins: Variant = saved_rules.get(id)
			if (wins is int or wins is float) and is_finite(float(wins)) and wins >= 1:
				rules[id] = int(wins)
		if not rules.is_empty():
			oath_clears[realm_id] = rules

func oath_wins(realm_id: String, rule_id: String) -> int:
	return oath_clears.get(realm_id, {}).get(rule_id, 0)

func record_oath_clear(realm_id: String, rule_id: String) -> String:
	if realm_id not in Data.REALM_REWARD_ORDER or not Data.OATHS.has(rule_id):
		return ""
	var rules: Dictionary = oath_clears.get(realm_id, {})
	rules[rule_id] = oath_wins(realm_id, rule_id) + 1
	oath_clears[realm_id] = rules
	var reward: String = Data.OATHS[rule_id].reward
	if count(reward) > 0:
		return ""
	adjust(reward, 1)
	return reward

func rank() -> String:
	return Data.RANKS[rank_index()].title

func max_health() -> int:
	return Data.health_cap(rank_index(), skill_levels)

func rank_index() -> int:
	for index in range(Data.RANKS.size() - 1, 0, -1):
		if xp >= Data.RANKS[index].xp:
			return index
	return 0

func rank_summary() -> Dictionary:
	var index := rank_index()
	var entry: Dictionary = Data.RANKS[index]
	var capped := index == Data.RANKS.size() - 1
	var next: Dictionary = {} if capped else Data.RANKS[index + 1]
	var required := 0 if capped else int(next.xp) - int(entry.xp)
	var current := clampi(xp - int(entry.xp), 0, required)
	return {"index": index, "title": entry.title, "current": current, "required": required,
		"remaining": required - current, "next_title": next.get("title", ""), "capped": capped,
		"health_bonus": int(entry.health) - int(Data.RANKS[0].health), "damage_bonus": int(entry.damage)}

func learned(id: String) -> bool:
	return Data.SKILLS.has(id)

func choose_star_form(form: String) -> bool:
	if not Data.FieldArts.FORMS.has(form) or star_form == form:
		return false
	star_form = form
	return true

func is_active_skill(id: String) -> bool:
	return learned(id) and Data.SKILLS[id].effect != "passive"

func assign(id: String, slot: int) -> bool:
	if slot not in range(slots.size()) or (not id.is_empty() and not is_active_skill(id)):
		return false
	if slots[slot] == id:
		return false
	_assign_loadout(slots, id, slot)
	return true

func skill_level(id: String) -> int:
	return skill_levels.get(id, 1)

func remaining_skill_points() -> int:
	return Data.remaining_skill_points(skill_levels, rank_index())

func change_skill_level(id: String, invest: bool) -> bool:
	return learned(id) and Data.change_skill_proficiency(skill_levels, rank_index(), id, skill_level(id), invest)

func _restore_skill_levels(raw: Variant) -> void:
	skill_levels = Data.normal_skill_levels(raw, rank_index())

func skill_power(id: String) -> float:
	return Data.skill_level_scale(skill_level(id))

func spell_damage_scale() -> float:
	var weapon := held_weapon()
	return float(Data.Equipment.weapon(weapon).skill_scale) * Data.combat_damage_scale(rank_index(), passive_bonus("mastery", weapon))

func passive_bonus(stat: String, tested_weapon: Variant = null) -> float:
	var weapon_id := held_weapon() if tested_weapon == null else str(tested_weapon)
	return Data.passive_bonus(stat, skill_levels, weapon_id)

func _copy_loadout(saved: Variant, loadout: Array[String], weapons: bool) -> void:
	if not saved is Array or saved.size() != loadout.size():
		return
	loadout.fill("")
	for index in saved.size():
		var id := str(saved[index])
		var allowed := Data.Equipment.WEAPONS.has(id) and count(id) > 0 if weapons else Data.Equipment.CONSUMABLES.has(id)
		if allowed and id not in loadout:
			loadout[index] = id

func held_weapon() -> String:
	return "" if active_weapon_slot < 0 else weapon_slots[active_weapon_slot]

func activate_weapon_slot(index: int) -> bool:
	if index < -1 or index >= weapon_slots.size() or (index >= 0 and (weapon_slots[index].is_empty() or count(weapon_slots[index]) == 0)):
		return false
	var old_weapon := held_weapon()
	active_weapon_slot = index
	_exchange_weapon_bar(old_weapon)
	return true

func _exchange_weapon_bar(old_weapon: String) -> void:
	var next := held_weapon()
	if old_weapon == next:
		return
	weapon_art_loadouts[old_weapon] = slots.duplicate()
	if weapon_art_loadouts.has(next):
		slots.assign(weapon_art_loadouts[next])

func _stored_weapon_art_loadouts() -> Dictionary:
	var result := weapon_art_loadouts.duplicate()
	result[held_weapon()] = slots.duplicate()
	return result

func _restore_weapon_art_loadouts(raw: Variant) -> void:
	if not raw is Dictionary:
		return
	for weapon_id: Variant in raw:
		if not weapon_id is String or (not weapon_id.is_empty() and (not Data.Equipment.WEAPONS.has(weapon_id) or count(weapon_id) == 0)):
			continue
		var source: Variant = raw[weapon_id]
		if not source is Array or source.size() != slots.size():
			continue
		var result: Array[String] = []
		for value: Variant in source:
			result.append(value if value is String and is_active_skill(value) and value not in result else "")
		weapon_art_loadouts[weapon_id] = result

func assign_weapon(id: String, index: int) -> bool:
	if index not in range(weapon_slots.size()) or weapon_slots[index] == id:
		return false
	var held := held_weapon()
	if id.is_empty():
		if index == active_weapon_slot:
			return false
	elif not Data.Equipment.WEAPONS.has(id) or count(id) == 0:
		return false
	elif index == active_weapon_slot and id not in weapon_slots:
		var free := weapon_slots.find("")
		if free >= 0:
			weapon_slots[free] = held
	_assign_loadout(weapon_slots, id, index)
	if not held.is_empty() and held in weapon_slots:
		active_weapon_slot = weapon_slots.find(held)
	_exchange_weapon_bar(held)
	return true

func sell_weapon(id: String) -> int:
	var refund := Data.Equipment.sell_price(id)
	var owned := count(id)
	if refund <= 0 or id == Data.Equipment.STARTER_WEAPON or id == held_weapon() or owned <= 0:
		return 0
	if owned == 1:
		var slot := weapon_slots.find(id)
		if slot >= 0:
			weapon_slots[slot] = ""
	adjust(id, -1)
	spirit_stones += refund
	return refund

func restore_weapon_preparation(prepared: Array, held: String) -> void:
	var old_weapon := held_weapon()
	_copy_loadout(prepared, weapon_slots, true)
	active_weapon_slot = weapon_slots.find(held) if not held.is_empty() else -1
	_exchange_weapon_bar(old_weapon)

func assign_medicine(id: String, index: int) -> bool:
	if index not in range(medicine_slots.size()) or medicine_slots[index] == id:
		return false
	if not id.is_empty() and (not Data.Equipment.CONSUMABLES.has(id) or count(id) == 0):
		return false
	_assign_loadout(medicine_slots, id, index)
	return true

func _assign_loadout(loadout: Array[String], id: String, index: int) -> void:
	var previous := loadout.find(id) if not id.is_empty() else -1
	if previous >= 0 and previous != index:
		loadout[previous] = loadout[index]
	loadout[index] = id
