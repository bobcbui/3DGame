extends SubViewport

signal foe_defeated(eligible_peers: Array[int])

const Data := preload("res://games/cultivation/cultivation_data.gd")
const Enemy := preload("res://games/cultivation/cultivation_enemy.gd")
const Spells := preload("res://games/cultivation/cultivation_spell_runtime.gd")
const Frost := preload("res://games/cultivation/cultivation_frost_mechanics.gd")
const Bell := preload("res://games/cultivation/cultivation_bell_mechanics.gd")
const Recovery := preload("res://games/cultivation/cultivation_recovery.gd")
const Exploration := preload("res://scripts/exploration.gd")
const DirectionalJump := preload("res://games/cultivation/cultivation_directional_jump.gd")
const DirectionalDash := preload("res://games/cultivation/cultivation_directional_dash.gd")
const CombatPose := preload("res://games/cultivation/cultivation_combat_pose.gd")
const CampView := preload("res://games/cultivation/cultivation_pine_camp_view.gd")
const TrialCollision := preload("res://games/cultivation/cultivation_trial_collision.gd")
const WALK_LIMIT := Exploration.RUN_SPEED + 0.65
const BELL_STANCE_TOLERANCE := 0.75
const MAX_MEDICINES := 99
const PINE_COURIER_SPEED := 2.35
const ROSTER_LIMIT := 4

enum PineCargo { NONE, PURSUIT, CAUGHT, ESCAPED, CLAIMED }

# SpellRuntime reads the same combat interface it uses in the local Session.
class Fighter extends RefCounted:
	var arena: SubViewport
	var id: int
	var position := Data.TRIAL_ENTRY
	var desired := Data.TRIAL_ENTRY
	var facing := PI
	var rotation := Vector3(0, PI, 0)
	var character: Fighter:
		get: return self
	var player: Fighter:
		get: return self
	var progress: Fighter:
		get: return self
	var journal: Fighter:
		get: return self
	var current_map: Node3D:
		get: return arena.landscape
	var enemies: Array[Enemy]:
		get: return _combat_enemies()
	var station_patrols := {"enemies": []}
	var spells := Spells.new()
	var weapon: Dictionary
	var weapon_id := ""
	var prepared: Array[String] = ["", "", ""]
	var slots: Array[String] = []
	var star_form := ""
	var weapon_upgrades: Dictionary[String, int] = {}
	var tide_rune := ""
	var levels: Dictionary[String, int] = {}
	var passive_levels: Dictionary = {}
	var _proficiency_levels: Dictionary[String, int] = {}
	var _room_proficiency := false
	var mastery := 0.0
	var cultivation_rank := 0
	var medicines: Dictionary[String, int] = {}
	var health_cap := Data.health_cap(0, {})
	var health := float(health_cap)
	var qi := 100.0
	var lantern := false
	var frost_clean := true
	var pine_ward := false
	var pine_cache := false
	var claimed := false
	var basic_cooldown := 0.0
	var medicine_cooldown := 0.0
	var cooldowns: Dictionary[String, float] = {}
	var ward_health := 0.0
	var ward_left := 0.0
	var dash_left := 0.0
	var dash_speed := 0.0
	var dash_direction := Vector3.ZERO
	var dash_id := 0
	var dash_facing := 0.0
	var dash_point := Vector3.ZERO
	var dash_authoritative := false
	var dash_finished_revision := 0
	var dash_cancelled := false
	var dodged_this_step := false
	var combat_left := 0.0
	var recovery_left := 0.0
	var airborne := false
	var jump_height := 0.0
	var jump_id := 0
	var jump_left := 0.0
	var jump_cooldown := 0.0
	var jump_origin := Vector3.ZERO
	var jump_landing := Vector3.ZERO
	var jump_facing := 0.0
	var jump_cancelled := false
	var jump_landing_revision := 0
	var retreat_revision := 0
	var retreat_point := Vector3.ZERO
	var combat_pose_id := 0
	var combat_pose_kind := ""
	var combat_pose_left := 0.0
	var combat_pose_facing := 0.0
	var notice := ""
	var notice_id := 0

	func max_health() -> int:
		return health_cap

	func notify(message: String) -> void:
		if not message.is_empty():
			notice = message
			notice_id += 1

	func _impact(point: Vector3, radius: float, tint: Color) -> void:
		arena.record_impact(point, radius, tint)

	func _combat_feedback(kind: String, point: Vector3, amount := 0) -> void:
		if amount > 0 or kind in ["shield_break", "talisman", "lantern_out"]:
			arena._record_effect({"point": point, "feedback": kind, "amount": amount})

	func apply_incoming_damage(incoming: int) -> float:
		var applied := spells.guarded_damage(float(incoming))
		var previous_health := health
		var blocked := minf(ward_health, applied)
		ward_health -= blocked
		health = maxf(0.0, previous_health - (applied - blocked))
		if blocked > 0.0:
			_combat_feedback("absorb", position, roundi(blocked))
			if ward_health <= 0.0:
				ward_left = 0.0
				_combat_feedback("shield_break", position)
		if health < previous_health:
			_combat_feedback("player_damage", position, roundi(previous_health - health))
			mark_combat()
		arena.record_sound(position, "guard" if blocked >= applied else "hurt")
		return blocked

	func _hit(foe: Enemy, damage: int) -> void:
		arena.hit_enemy(foe, damage, id)

	func _combat_enemies() -> Array[Enemy]:
		return arena.combat_enemies(id)

	func _closest_enemy(reach: float) -> Enemy:
		var closest: Enemy
		var best := reach * reach
		for foe: Enemy in _combat_enemies():
			var separation := Vector2(foe.position.x - position.x, foe.position.z - position.z).length_squared()
			if separation <= best:
				closest = foe
				best = separation
		return closest

	func _spell_damage_scale() -> float:
		return float(weapon.skill_scale) * _cultivation_damage_scale()

	func _cultivation_damage_scale() -> float:
		return Data.combat_damage_scale(cultivation_rank, mastery) * Data.Equipment.upgrade_multiplier(weapon_upgrades.get(weapon_id, 0))

	func _spell_target(aim: Vector3, reach: float) -> Vector3:
		return _spell_surface(Data.FieldArts.aimed_point(position, facing, aim, reach))

	func _spell_surface(point: Vector2) -> Vector3:
		return arena.spell_surface(point)

	func _tide_rune() -> String:
		return tide_rune

	func _spell_pull(foe: Enemy, toward: Vector3, distance: float) -> Vector3:
		return arena.spell_pull(foe, toward, distance)

	func _spell_displace(direction: Vector2, distance: float) -> void:
		var landing: Vector3 = arena.spell_displace(position, direction, distance)
		if not Vector2(landing.x, landing.z).is_equal_approx(Vector2(position.x, position.z)):
			position = landing
		desired = position
		interrupt_dash()
		retreat_revision += 1
		retreat_point = position

	func _start_directional_dash(direction: Vector3, duration: float, speed: float) -> bool:
		if health <= 0.0 or airborne or jump_left > 0.0 or dash_left > 0.0 or not direction.is_finite() \
				or not is_finite(duration) or not is_finite(speed) or duration <= 0.0 or speed <= 0.0:
			return false
		var axis := Vector3(direction.x, 0.0, direction.z).normalized()
		if axis.is_zero_approx():
			return false
		dash_id += 1
		dash_authoritative = true
		dash_cancelled = false
		dash_finished_revision = 0
		dash_direction = axis
		dash_left = duration
		dash_speed = speed
		dash_facing = atan2(axis.x, axis.z)
		dash_point = position
		facing = dash_facing
		rotation.y = facing
		desired = position
		return true

	func _start_legacy_dash(direction: Vector3, duration: float, speed: float) -> void:
		if directional_dash_active():
			_record_directional_dash_stop()
		dash_id += 1
		dash_authoritative = false
		dash_cancelled = false
		dash_direction = direction
		dash_left = duration
		dash_speed = speed

	func directional_dash_active() -> bool:
		return dash_authoritative and dash_left > 0.0

	func advance_directional_dash(delta: float, surface: Callable) -> bool:
		var elapsed := minf(delta, dash_left)
		var step := DirectionalDash.step(position, dash_direction, elapsed * dash_speed, surface)
		dodged_this_step = not position.is_equal_approx(step.point)
		position = step.point
		dash_point = position
		desired = position
		dash_left = maxf(0.0, dash_left - elapsed)
		if not step.blocked and dash_left > 0.000001:
			return false
		dash_left = 0.0
		_record_directional_dash_stop()
		return true

	func _record_directional_dash_stop() -> void:
		dash_point = position
		retreat_revision += 1
		retreat_point = position
		dash_finished_revision = retreat_revision

	func interrupt_dash() -> void:
		if directional_dash_active():
			dash_cancelled = true
			dash_point = position
		dash_left = 0.0
		dodged_this_step = false

	func dash_snapshot() -> Dictionary:
		return {"dash_id": dash_id, "dash_left": dash_left, "dash_direction": dash_direction, "dash_speed": dash_speed,
			"dash_authoritative": dash_authoritative, "dash_facing": dash_facing, "dash_point": dash_point,
			"dash_finished_revision": dash_finished_revision, "dash_cancelled": dash_cancelled}

	func basic_combat_pose(target: Vector3, audible := false) -> void:
		var family: String = weapon.family
		var aim := CombatPose.facing(position, target, facing)
		_set_combat_pose(CombatPose.basic(family), aim)
		if family in Data.Equipment.LESSON_WEAPONS:
			var shot := Data.Equipment.ranged_shot(weapon, position, target, aim)
			arena._record_trace(shot.start, shot.finish, shot.width, shot.tint, shot.style, weapon_id, id)
			if audible:
				arena.record_sound(position, shot.cue)
		elif CombatPose.has_sword_wave(family):
			# Keep the swing visual on the sound event so both use the same effect ID.
			arena._record_effect({"point": position, "sound": "slash" if audible else "",
				"sword_wave_weapon": weapon_id, "sword_wave_facing": CombatPose.swing_facing(facing, aim)})
		elif audible:
			arena.record_sound(position, "slash")

	func _set_combat_pose(kind: String, heading: float) -> void:
		if kind.is_empty():
			return
		combat_pose_id += 1
		combat_pose_kind = kind
		combat_pose_left = CombatPose.duration(kind)
		combat_pose_facing = heading

	func clear_combat_pose() -> void:
		combat_pose_left = 0.0
		combat_pose_kind = ""

	func combat_pose_snapshot() -> Dictionary:
		return {"combat_pose_id": combat_pose_id, "combat_pose_kind": combat_pose_kind,
			"combat_pose_left": combat_pose_left, "combat_pose_facing": combat_pose_facing}

	func mark_combat() -> void:
		combat_left = Data.WeaponArts.COMBAT_SECONDS

	func defer_recovery() -> void:
		recovery_left = Recovery.COMBAT_REST

	func can_jump(target: Vector3) -> bool:
		return health > 0.0 and not airborne and jump_left <= 0.0 and jump_cooldown <= 0.0 \
			and dash_left <= 0.0 and not dodged_this_step and target.is_finite()

	func begin_jump(target: Vector3, surface: Callable) -> bool:
		if not can_jump(target):
			return false
		var route := DirectionalJump.plan(position, target, facing, surface)
		if route.is_empty():
			return false
		jump_id += 1
		jump_origin = route.origin
		jump_landing = route.landing
		jump_facing = route.facing
		jump_cancelled = false
		jump_landing_revision = 0
		jump_left = DirectionalJump.DURATION
		jump_cooldown = DirectionalJump.COOLDOWN
		position = jump_origin
		desired = position
		facing = jump_facing
		rotation.y = facing
		airborne = true
		return true

	func advance_jump(delta: float) -> bool:
		if jump_left <= 0.0:
			return false
		jump_left = maxf(0.0, jump_left - delta)
		position = DirectionalJump.sample(jump_origin, jump_landing, jump_left)
		desired = position
		airborne = jump_left > 0.0
		if not airborne:
			retreat_revision += 1
			retreat_point = position
			jump_landing_revision = retreat_revision
		return not airborne

	func cancel_jump() -> void:
		if jump_left > 0.0:
			jump_left = 0.0
			jump_cancelled = true
			airborne = false

	func jump_snapshot() -> Dictionary:
		return {"jump_id": jump_id, "jump_left": jump_left, "jump_cooldown": jump_cooldown,
			"jump_origin": jump_origin, "jump_landing": jump_landing, "jump_facing": jump_facing,
			"jump_cancelled": jump_cancelled, "jump_landing_revision": jump_landing_revision}

	func preparation_snapshot(locked: bool) -> Dictionary:
		return {"weapon": weapon_id, "prepared": prepared.duplicate(), "slots": slots.duplicate(),
			"cultivation_rank": cultivation_rank,
			"weapon_preparation_locked": locked, "combat_left": combat_left,
			"retreat_revision": retreat_revision, "retreat_point": retreat_point}

	func protection_snapshot() -> Dictionary:
		var living := health > 0.0
		var ward_active := living and ward_health > 0.0 and ward_left > 0.0
		return {"ward_health": ward_health if ward_active else 0.0,
			"ward_left": ward_left if ward_active else 0.0,
			"guard_left": spells.guard_left if living else 0.0}

	func restore_trusted_protection(state: Dictionary) -> void:
		if health <= 0.0:
			return
		var points := float(state.get("ward_health", 0.0))
		var duration := float(state.get("ward_left", 0.0))
		var ward_active := is_finite(points) and is_finite(duration) and points > 0.0 and duration > 0.0
		ward_health = points if ward_active else 0.0
		ward_left = duration if ward_active else 0.0
		spells.restore_protection(state)
		if not ward_active:
			spells.take_counter()

	func clear_protection() -> void:
		ward_health = 0.0
		ward_left = 0.0
		spells.clear_protection()

	func load_build(build: Dictionary) -> void:
		cultivation_rank = maxi(0, _validated_cultivation_rank(build.get("cultivation_rank", 0)))
		var supplied_passives: Variant = _validated_passive_levels(build.get("passive_levels", {}))
		passive_levels = supplied_passives if supplied_passives is Dictionary else {}
		_room_proficiency = build.has("skill_levels")
		if _room_proficiency:
			_proficiency_levels = Data.normal_skill_levels(build.skill_levels, cultivation_rank)
			passive_levels = Data.passive_levels(_proficiency_levels)
		var held: Variant = build.get("weapon", "")
		if _known_weapon(held):
			weapon_id = held
		var requested := _prepared_slots(build.get("prepared"))
		if requested.size() == prepared.size() and (weapon_id.is_empty() or weapon_id in requested):
			prepared = requested
		else:
			prepared[0] = weapon_id
		_configure_loadout(build)
		health = _bounded(build.get("health"), 1.0, health_cap, health_cap)
		qi = _bounded(build.get("qi"), 0.0, 100.0, 100.0)
		combat_left = _bounded(build.get("combat_left"), 0.0, Data.WeaponArts.COMBAT_SECONDS, 0.0)
		recovery_left = _bounded(build.get("recovery_left"), 0.0, Recovery.COMBAT_REST, 0.0)
		basic_cooldown = _bounded(build.get("basic_cooldown"), 0.0, 2.0, 0.0)
		jump_cooldown = _bounded(build.get("jump_cooldown"), 0.0, DirectionalJump.COOLDOWN, 0.0)
		cooldowns.clear()
		var raw_cooldowns: Variant = build.get("cooldowns")
		if raw_cooldowns is Dictionary:
			for art_id: String in Data.SKILLS:
				var limit := float(Data.SKILLS[art_id].get("cooldown", 0.0))
				var left := _bounded(raw_cooldowns.get(art_id), 0.0, limit, 0.0)
				if left > 0.0:
					cooldowns[art_id] = left
		medicine_cooldown = _bounded(build.get("medicine_cooldown"), 0.0, Data.Equipment.MEDICINE_COOLDOWN, 0.0)
		medicines.clear()
		var raw_medicines: Variant = build.get("medicines")
		if raw_medicines is Dictionary:
			for medicine_id: String in Data.Equipment.CONSUMABLES:
				medicines[medicine_id] = int(_bounded(raw_medicines.get(medicine_id), 0, MAX_MEDICINES, 0))

	func apply_loadout(build: Dictionary, preparation_locked: bool) -> bool:
		var held: Variant = build.get("weapon", weapon_id)
		var rank := _validated_cultivation_rank(build.get("cultivation_rank", cultivation_rank))
		var next_passives: Variant = _validated_passive_levels(build.get("passive_levels", passive_levels))
		if not _known_weapon(held) or rank < 0 or next_passives == null:
			return false
		var requested := _prepared_slots(build.prepared) if build.has("prepared") else prepared
		if requested.size() != prepared.size() or (held != "" and held not in requested):
			return false
		if preparation_locked and (requested != prepared or (held == "" and not weapon_id.is_empty())):
			return false
		var ratio := health / health_cap
		weapon_id = held
		prepared = requested
		cultivation_rank = maxi(cultivation_rank, rank)
		if not _room_proficiency:
			passive_levels = next_passives
		_configure_loadout(build)
		health = clampf(ratio * health_cap, 0.0, health_cap)
		return true

	func apply_skill_proficiency(skill_levels: Dictionary) -> void:
		if not _room_proficiency:
			return
		var ratio := health / health_cap
		_proficiency_levels.assign(skill_levels)
		passive_levels = Data.passive_levels(_proficiency_levels)
		_configure_loadout(loadout_snapshot())
		health = clampf(ratio * health_cap, 0.0, health_cap)

	static func _validated_cultivation_rank(input: Variant) -> int:
		return input if input is int and input >= 0 and input < Data.RANKS.size() else -1

	static func _validated_passive_levels(input: Variant) -> Variant:
		if not input is Dictionary or input.size() > Data.PASSIVE_IDS.size():
			return null
		for id: Variant in input:
			var level: Variant = input[id]
			if not id is String or id not in Data.PASSIVE_IDS or not level is int or level < 1 or level > Data.MAX_SKILL_LEVEL:
				return null
		return Data.passive_levels(input)

	func loadout_snapshot() -> Dictionary:
		return {"weapon": weapon_id, "prepared": prepared.duplicate(), "slots": slots.duplicate(),
			"levels": levels.duplicate(), "max_health": health_cap, "mastery": mastery,
			"star_form": star_form, "tide_rune": tide_rune, "passive_levels": passive_levels.duplicate()}

	func switch_prepared_weapon(loadout: Dictionary) -> bool:
		if loadout.size() != 8 + int(loadout.has("passive_levels")) or not loadout.has_all(
				["weapon", "prepared", "slots", "levels", "max_health", "mastery", "star_form", "tide_rune"]):
			return false
		if loadout.has("passive_levels"):
			var supplied: Variant = _validated_passive_levels(loadout.passive_levels)
			if supplied == null or (not _room_proficiency and supplied != passive_levels):
				return false
		var held: Variant = loadout.get("weapon")
		var requested: Variant = loadout.get("prepared")
		if not held is String or held.is_empty() or held not in prepared or not requested is Array or requested != prepared:
			return false
		var form: Variant = loadout.get("star_form")
		var rune: Variant = loadout.get("tide_rune")
		if not form is String or not Data.FieldArts.FORMS.has(form) or not rune is String or not Data.FieldArts.TIDE_RUNES.has(rune):
			return false
		var family: String = Data.Equipment.weapon(held).family
		if family != "tide" and not rune.is_empty():
			return false
		return _valid_switch_slots(loadout.get("slots"), loadout.get("levels")) and apply_loadout(loadout, true)

	static func _valid_switch_slots(raw_slots: Variant, raw_levels: Variant) -> bool:
		if not raw_slots is Array or raw_slots.size() != Data.SKILL_KEYS.size() or not raw_levels is Dictionary:
			return false
		var known := {}
		for id: Variant in raw_slots:
			if not id is String:
				return false
			if id.is_empty():
				continue
			if not Data.SKILLS.has(id) or Data.SKILLS[id].effect == "passive" or known.has(id):
				return false
			known[id] = true
		if raw_levels.size() > known.size():
			return false
		for id: Variant in raw_levels:
			var level: Variant = raw_levels[id]
			if not known.has(id) or not level is int or level < 1 or level > Data.MAX_SKILL_LEVEL:
				return false
		return true

	func _configure_loadout(build: Dictionary) -> void:
		if build.has("weapon_upgrades"):
			weapon_upgrades = Data.Equipment.valid_upgrades(build.weapon_upgrades)
		weapon = Data.Equipment.weapon(weapon_id)
		star_form = Data.FieldArts.normalized_form(build.get("star_form", star_form))
		tide_rune = Data.FieldArts.normalized_tide_rune(build.get("tide_rune")) if weapon.family == "tide" else ""
		health_cap = Data.health_cap(cultivation_rank, passive_levels)
		mastery = Data.passive_bonus("mastery", passive_levels, weapon_id)
		slots.resize(Data.SKILL_KEYS.size())
		slots.fill("")
		var raw_slots: Variant = build.get("slots")
		if raw_slots is Array:
			for index in mini(raw_slots.size(), slots.size()):
				var art_id: Variant = raw_slots[index]
				if art_id is String and Data.SKILLS.has(art_id) and Data.SKILLS[art_id].effect != "passive" and art_id not in slots \
						and (not _room_proficiency or art_id in Data.STARTER_ARTS or _proficiency_levels.has(art_id)):
					slots[index] = art_id
		Data.fill_skill_bar(slots)
		levels.clear()
		var raw_levels: Variant = _proficiency_levels if _room_proficiency else build.get("levels")
		if raw_levels is Dictionary:
			for art_id: String in slots:
				if not art_id.is_empty():
					levels[art_id] = int(_bounded(raw_levels.get(art_id), 1.0, Data.MAX_SKILL_LEVEL, 1.0))

	func basic_attack() -> bool:
		if basic_cooldown > 0.0:
			return false
		return _perform_basic_attack(_closest_enemy(weapon.reach))

	func basic_attack_selected(foe: Enemy) -> bool:
		if basic_cooldown > 0.0 or not is_instance_valid(foe) or foe.is_queued_for_deletion() or foe.health <= 0:
			return false
		var reach := float(weapon.reach)
		var offset := Vector2(foe.position.x - position.x, foe.position.z - position.z)
		return offset.length_squared() <= reach * reach and _perform_basic_attack(foe)

	func _perform_basic_attack(foe: Enemy) -> bool:
		basic_cooldown = float(weapon.interval)
		basic_combat_pose(foe.position if foe != null else Vector3.INF, true)
		if foe == null:
			return true
		_impact(foe.position, 0.8, Color("eeddb9"))
		_hit(foe, roundi(float(weapon.damage) * _cultivation_damage_scale()))
		mark_combat()
		return true

	func cast_slot(slot: int, aim := Vector3.INF) -> bool:
		if slot < 0 or slot >= slots.size() or slots[slot].is_empty() or Data.SKILLS[slots[slot]].has("trigger"):
			return false
		return cast_art(slots[slot], aim)

	func cast_bound(slot: int, target: Vector3, expected_weapon: String, expected_art: String) -> bool:
		if slot not in range(slots.size()) or weapon_id != expected_weapon or slots[slot] != expected_art:
			return false
		return cast_slot(slot, target)

	func cast_art(art_id: String, aim := Vector3.INF, automatic := false) -> bool:
		if cooldowns.get(art_id, 0.0) > 0.0:
			return false
		var art: Dictionary = Data.SKILLS[art_id]
		if not automatic and ((airborne and art.get("requires_ground", false)) or \
				(jump_left > 0.0 and DirectionalJump.blocks_art(art))):
			notify("落地后可施展%s" % art.name)
			return false
		var cost := 0.0 if automatic else float(art.cost)
		if not automatic and qi < cost:
			notify("灵力不足")
			return false
		if automatic:
			cooldowns[art_id] = float(art.cooldown)
		var scale := Data.art_effect_scale(art, levels.get(art_id, 1), weapon.family)
		var origin := position
		var heading := facing
		if not spells.cast(self, art, scale, aim):
			return false
		var pose := "" if automatic else CombatPose.art(art)
		if not pose.is_empty():
			var aimed: bool = art.effect in ["starfall", "tide_pool"] or art.get("aimed", false) or art.get("discharge_pool", false)
			_set_combat_pose(pose, CombatPose.facing(origin, aim if aimed else Vector3.INF, heading))
		arena.record_sound(position, art_id, true)
		if int(art.get("damage", 0)) > 0:
			mark_combat()
		if Recovery.offensive(art):
			defer_recovery()
		qi -= cost
		if not automatic:
			cooldowns[art_id] = float(art.cooldown)
		return true

	func check_lotus() -> void:
		if health > 0.0 and health < health_cap * 0.5 and "lotus" in slots:
			cast_art("lotus", Vector3.INF, true)

	func trigger_reactions(allow_legacy := true) -> void:
		if "counter" in slots:
			cast_art("counter", Vector3.INF, true)
		if not allow_legacy:
			return
		for art_id in slots:
			if art_id.is_empty() or art_id == "counter":
				continue
			var trigger: String = Data.SKILLS[art_id].get("trigger", "")
			if trigger == "hurt" or (trigger == "hurt_below_half" and health < health_cap * 0.5):
				cast_art(art_id)

	func tick_resources(delta: float) -> void:
		qi = minf(100.0, qi + delta * 9.0)
		combat_pose_left = maxf(0.0, combat_pose_left - delta)
		var combat_remaining := combat_left - delta
		combat_left = combat_remaining if combat_remaining > 0.000001 else 0.0
		basic_cooldown = maxf(0.0, basic_cooldown - delta)
		jump_cooldown = maxf(0.0, jump_cooldown - delta)
		medicine_cooldown = maxf(0.0, medicine_cooldown - delta)
		ward_left = maxf(0.0, ward_left - delta)
		if ward_left <= 0.0:
			ward_health = 0.0
		for art_id: String in cooldowns.keys():
			var left := float(cooldowns[art_id]) - delta
			if left <= 0.000001:
				cooldowns.erase(art_id)
			else:
				cooldowns[art_id] = left
		check_lotus()
		health = Recovery.heal(health, health_cap, recovery_left, delta)
		recovery_left = Recovery.remaining(recovery_left, delta)

	func use_medicine(medicine_id: String) -> bool:
		if medicine_cooldown > 0.0 or health >= health_cap or medicines.get(medicine_id, 0) <= 0:
			return false
		var medicine := Data.Equipment.medicine(medicine_id)
		if medicine.is_empty():
			return false
		medicines[medicine_id] -= 1
		medicine_cooldown = float(medicine.cooldown)
		var previous_health := health
		health = minf(health_cap, previous_health + float(medicine.heal))
		_combat_feedback("heal", position, roundi(health - previous_health))
		arena.record_sound(position, "springwell")
		_impact(position, 1.0, Color("a5e6bb"))
		return true

	func restock_medicine(medicine_id: String) -> void:
		if Data.Equipment.CONSUMABLES.has(medicine_id):
			medicines[medicine_id] = mini(MAX_MEDICINES, int(medicines.get(medicine_id, 0)) + 1)

	static func _known_weapon(id: Variant) -> bool:
		return id is String and (id.is_empty() or Data.Equipment.WEAPONS.has(id))

	static func _prepared_slots(raw: Variant) -> Array[String]:
		var result: Array[String] = ["", "", ""]
		if not raw is Array or raw.size() > result.size():
			return []
		for index in raw.size():
			var id: Variant = raw[index]
			if not _known_weapon(id) or (id != "" and id in result):
				return []
			result[index] = id
		return result

	static func _bounded(input: Variant, low: float, high: float, fallback: float) -> float:
		if (input is float or input is int) and is_finite(float(input)):
			return clampf(float(input), low, high)
		return fallback

var actors: Dictionary[int, Fighter] = {}
var closed := false
var realm := ""
var rule := ""
var serial := 0
var landscape: Node3D
var chest_point := Vector3.INF
var chest: bool:
	get: return chest_point.is_finite() and _foes.is_empty() and _chest_seed >= 0
var pine_route := ""
var pine_cargo := PineCargo.NONE

var _foes: Dictionary[int, Enemy] = {}
var _definitions: Dictionary[int, Dictionary] = {}
var _retired_combat_pose_ids: Dictionary[int, int] = {}
var _enemy_count := 0
var _chest_seed := -1
var _guardian: Enemy
var _courier: Enemy
var _frost: Frost
var _bell: Bell
var _pine_collision: Node3D
var _bell_peer := 0
var _frost_hit: Dictionary[int, bool] = {}
var _effects: Array[Dictionary] = []
var _effect_id := 0
var _clock := 0.0

func _init() -> void:
	own_world_3d = true
	size = Vector2i(2, 2)
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	handle_input_locally = false

func _ready() -> void:
	if not realm.is_empty() and not closed:
		_build_arena()

func setup(realm_id: String, rule_id: String, instance_serial: int) -> void:
	if not realm.is_empty():
		return
	if realm_id == "trial" or realm_id not in Data.REALM_REWARD_ORDER or (not rule_id.is_empty() and not Data.OATHS.has(rule_id)):
		closed = true
		return
	realm = realm_id
	rule = rule_id
	serial = instance_serial
	if is_node_ready():
		_build_arena()

func _build_arena() -> void:
	landscape = Node3D.new()
	landscape.name = "CoopSimulation"
	add_child(landscape)
	TrialCollision.build(landscape, Data.TRIAL)
	if realm == "frost":
		_frost = Frost.new()
		_frost.bind(landscape, Data.TRIAL)
	elif realm == "bell":
		_bell = Bell.new()
		_bell.bind(landscape, Data.TRIAL)
	elif realm == Data.PINE_CAMP:
		_pine_collision = CampView.build_collision_only(landscape, Data.TRIAL)
	for entry in Data.Realms.lineup(realm):
		_spawn(entry)

func join(peer_id: int, build: Dictionary) -> bool:
	if actors.has(peer_id):
		return true
	if closed or realm.is_empty() or peer_id <= 0 or actors.size() >= ROSTER_LIMIT:
		return false
	var actor := Fighter.new()
	actor.arena = self
	actor.id = peer_id
	actor.combat_pose_id = _retired_combat_pose_ids.get(peer_id, 0)
	actor.spells.trace_cast.connect(_record_trace)
	actor.spells.projectile_cast.connect(_record_trace)
	actor.load_build(build)
	actor.lantern = rule == "lantern"
	actor.pine_ward = pine_route == "rescue"
	actors[peer_id] = actor
	return true

func update_loadout(peer_id: int, build: Dictionary) -> bool:
	var actor := _living(peer_id)
	return actor != null and actor.apply_loadout(build, true)

func switch_prepared_weapon(peer_id: int, build: Dictionary) -> bool:
	var actor := _living(peer_id)
	return actor != null and actor.switch_prepared_weapon(build)

func part(peer_id: int) -> void:
	var actor := actors.get(peer_id) as Fighter
	if actor != null:
		if actor.combat_pose_id > 0:
			_retired_combat_pose_ids[peer_id] = actor.combat_pose_id
		actor.spells.clear()
		actors.erase(peer_id)
		if actors.is_empty():
			closed = true

func update_pose(peer_id: int, point: Vector3, facing: float, aim: float, retreat_revision := 0) -> void:
	var actor := _living(peer_id)
	if actor == null or retreat_revision != actor.retreat_revision or not point.is_finite() \
			or not is_finite(facing) or not is_finite(aim) or actor.jump_left > 0.0 or actor.directional_dash_active():
		return
	if not _held(peer_id) and actor.dash_left <= 0.0:
		actor.desired = _on_deck(point)
		actor.airborne = point.y - Data.TRIAL.y > Data.WeaponArts.AIRBORNE_CLEARANCE
		actor.jump_height = clampf(point.y - actor.desired.y, 0.0, 1.25)
	actor.facing = wrapf(facing, -PI, PI)
	actor.rotation.y = actor.facing

func jump(peer_id: int, target: Vector3) -> bool:
	var actor := _living(peer_id)
	return actor != null and not _held(peer_id) and actor.begin_jump(target, _jump_surface)

func attack(peer_id: int, slot: int, aim := Vector3.INF) -> bool:
	var actor := _living(peer_id)
	if actor == null or _held(peer_id) or not is_instance_valid(landscape):
		return false
	return actor.basic_attack() if slot == -1 else actor.cast_slot(slot, aim)

func cast_bound(peer_id: int, slot: int, target: Vector3, expected_weapon: String, expected_art: String) -> bool:
	var actor := _living(peer_id)
	return actor != null and not _held(peer_id) and actor.cast_bound(slot, target, expected_weapon, expected_art)

func attack_selected(peer_id: int, foe_id: int) -> bool:
	var actor := _living(peer_id)
	if actor == null or _held(peer_id) or not is_instance_valid(landscape):
		return false
	return actor.basic_attack_selected(_foes.get(foe_id) as Enemy)

func strike_bell_face(peer_id: int, side: int, epoch: int) -> bool:
	var actor := _living(peer_id)
	if actor == null or _bell == null or not _bell.held() or _living(_bell_peer) == null or _held(peer_id) \
			or epoch <= 0 or epoch != _bell.bell_count or side < 0 or side >= Bell.FACES.size() \
			or actor.airborne or actor.dash_left > 0.0 or actor.dodged_this_step \
			or actor.basic_cooldown > 0.0 or _within(actor.position, _bell.bell_center, Bell.BELL_RADIUS):
		return false
	var stance := _bell.face_stance(side)
	if not stance.is_finite() or not _within(actor.position, stance, BELL_STANCE_TOLERANCE):
		return false
	var feedback := _bell.strike_face(side, false)
	if feedback.is_empty():
		return false
	actor.basic_cooldown = float(actor.weapon.interval)
	actor.basic_combat_pose(_bell.face_position(side), true)
	actor.notify(feedback)
	return true

func spell_surface(point: Vector2) -> Vector3:
	return Data.FieldArts.deck_surface(point, Data.TRIAL, Enemy.PLATFORM_BOUNDS)

func spell_pull(foe: Enemy, toward: Vector3, distance: float) -> Vector3:
	var sweep := Data.WeaponArts.displacement_sweep(landscape.get_world_3d().direct_space_state)
	return Data.WeaponArts.pull_toward(foe.position, toward, distance, _pull_surface, sweep)

func spell_displace(from: Vector3, direction: Vector2, distance: float) -> Vector3:
	var toward := from + Vector3(direction.x, 0.0, direction.y) * distance
	var sweep := Data.WeaponArts.displacement_sweep(landscape.get_world_3d().direct_space_state)
	var landing := Data.WeaponArts.pull_toward(from, toward, distance, _displacement_surface, sweep)
	return _on_deck(landing)

func _displacement_surface(point: Vector2) -> Vector3:
	var bounds := Enemy.PLATFORM_BOUNDS.grow(-0.18)
	return _pull_surface(point) if bounds.has_point(point - Vector2(Data.TRIAL.x, Data.TRIAL.z)) else Vector3.INF

func _jump_surface(point: Vector2) -> Vector3:
	var deck := _displacement_surface(point)
	if deck.is_finite() and _frost != null:
		for offset: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			if _frost.blocks_walk(deck + offset * 0.28):
				return Vector3.INF
	return deck

func _pull_surface(point: Vector2) -> Vector3:
	var surface := spell_surface(point)
	return Vector3.INF if _frost != null and _frost.blocks_walk(surface) else surface

func use_medicine(peer_id: int, id: String) -> bool:
	var actor := _living(peer_id)
	return actor != null and rule != "sealed" and not _held(peer_id) and actor.use_medicine(id)

func restock_medicine(peer_id: int, id: String) -> void:
	var actor := _living(peer_id)
	if actor != null:
		actor.restock_medicine(id)

func interact(peer_id: int, action: String) -> bool:
	var actor := _living(peer_id)
	if actor == null or not is_instance_valid(landscape):
		return false
	if _bell != null and _bell.held():
		if action in ["bell", "bell_inner"] and _held(peer_id):
			var feedback := _bell.inside_press()
			actor.notify(feedback)
			return not feedback.is_empty()
		if action == "bell_strike" and not _held(peer_id):
			return _strike_bell(actor)
	if realm != Data.PINE_CAMP:
		return false
	if action == "cache" and chest and pine_cargo in [PineCargo.CAUGHT, PineCargo.CLAIMED] and not actor.pine_cache and not actor.claimed:
		if _within(actor.position, Data.TRIAL + Data.PINE_WAGON, 1.9):
			actor.pine_cache = true
			pine_cargo = PineCargo.CLAIMED
			return true
	if not pine_route.is_empty() or action not in ["rescue", "cargo"]:
		return false
	var offset := Data.PINE_CAPTIVE if action == "rescue" else Data.PINE_WAGON
	if not _within(actor.position, Data.TRIAL + offset, 1.9):
		return false
	pine_route = action
	CampView.resolve_collision(_pine_collision, action)
	_spawn(Data.PINE_BOSS)
	if action == "rescue":
		for member in actors.values():
			member.pine_ward = true
	else:
		pine_cargo = PineCargo.PURSUIT
		_courier = _spawn(Data.PINE_COURIER)
	return true

func claim(peer_id: int) -> Dictionary:
	var actor := _living(peer_id)
	if not _can_claim_chest(actor) or actor.claimed:
		return {}
	actor.claimed = true
	return _claim_receipt(actor)

func claim_and_return(peer_id: int) -> Dictionary[int, Dictionary]:
	var rewards: Dictionary[int, Dictionary] = {}
	if not _can_claim_chest(_living(peer_id)):
		return rewards
	chest_point = Vector3.INF
	closed = true
	for actor: Fighter in actors.values():
		if actor.health <= 0.0:
			continue
		var receipt := _claim_receipt(actor)
		receipt["award"] = not actor.claimed
		actor.claimed = true
		rewards[actor.id] = receipt
	return rewards

func _can_claim_chest(actor: Fighter) -> bool:
	return actor != null and chest and Data.in_realm_chest_reach(actor.position, chest_point)

func _claim_receipt(actor: Fighter) -> Dictionary:
	var cargo := pine_cargo
	if cargo == PineCargo.CLAIMED and not actor.pine_cache:
		cargo = PineCargo.CAUGHT
	return {"seed": _chest_seed, "lantern": actor.lantern, "frost_clean": realm == "frost" and actor.frost_clean,
		"pine_route": pine_route, "pine_cargo": cargo}

func tick(delta: float) -> void:
	if not is_instance_valid(landscape) or actors.is_empty() or not is_finite(delta) or delta <= 0.0:
		return
	var remaining := minf(delta, 6.0)
	while remaining > 0.000001:
		var step := minf(remaining, 0.05)
		_tick_step(step)
		remaining -= step

func _tick_step(delta: float) -> void:
	_clock += delta
	while not _effects.is_empty() and _effects[0].until < _clock:
		_effects.pop_front()
	var live: Array[Fighter] = []
	for actor: Fighter in actors.values():
		if actor.health > 0.0:
			_tick_actor(actor, delta)
			if actor.health > 0.0:
				live.append(actor)
	if live.is_empty():
		closed = true
		return
	_tick_mechanics(delta, live)
	for foe: Enemy in combat_enemies():
		if not is_instance_valid(foe) or foe.is_queued_for_deletion():
			continue
		if foe == _courier:
			if foe.flee(delta, Data.TRIAL + Data.PINE_ESCAPE, PINE_COURIER_SPEED):
				pine_cargo = PineCargo.ESCAPED
				_remove_foe(foe)
			continue
		if foe == _guardian and ((_frost != null and _frost.active) or (_bell != null and _bell.guard_paused())):
			continue
		var target := _nearest(live, foe.position)
		if target != null:
			foe.raise_level(target.cultivation_rank + 1)
			foe.tick(delta, target.position)
	var has_survivor := false
	for actor in live:
		if _living(actor.id) == actor:
			actor.spells.tick_effects(actor, delta)
			has_survivor = true
	if not has_survivor:
		closed = true

func _tick_actor(actor: Fighter, delta: float) -> void:
	actor.tick_resources(delta)
	actor.spells.tick_protection(actor, delta)
	var held := _held(actor.id)
	actor.dodged_this_step = not held and actor.dash_left > 0.0
	if not held:
		if actor.jump_left > 0.0:
			actor.advance_jump(delta)
		elif actor.directional_dash_active():
			actor.advance_directional_dash(delta, _jump_surface)
		elif actor.dodged_this_step:
			_move_actor(actor, actor.position + actor.dash_direction * actor.dash_speed * minf(delta, actor.dash_left))
			actor.desired = actor.position
			actor.dash_left = _decay(actor.dash_left, delta)
		elif not actor.position.is_equal_approx(actor.desired):
			_move_actor(actor, actor.position.move_toward(actor.desired, WALK_LIMIT * delta))

func _tick_mechanics(delta: float, live: Array[Fighter]) -> void:
	if _frost != null and is_instance_valid(_guardian):
		var target := _nearest(live, _guardian.position)
		if target == null:
			return
		var previous := _guardian.position
		var event := _frost.tick(delta, _guardian, target.position, true)
		if event.has("windup"):
			_frost_hit.clear()
			record_sound(_guardian.position, "wolf_gust")
		elif event.has("stagger"):
			record_sound(_guardian.position, "frost")
		if _frost.active or not previous.is_equal_approx(_guardian.position):
			_guardian.animate_mechanic(delta, _guardian.position - previous)
		if event.has("blocked") or not previous.is_equal_approx(_guardian.position):
			_hit_lunge(live, previous, _guardian.position)
	if _bell != null:
		var captive := _living(_bell_peer)
		if captive == null:
			if _bell.guard_paused():
				_bell._release()
			captive = live[_bell.bell_count % live.size()]
		var paused := _bell.guard_paused()
		var held_before := _bell.held()
		var bell_note := _bell.tick(delta, captive.position, is_instance_valid(_guardian))
		if not bell_note.is_empty():
			record_sound(captive.position, "road_bell")
			captive.notify(bell_note)
		if _bell.guard_paused():
			_bell_peer = captive.id
			if not paused:
				_guardian.cancel_attack()
			_guardian.animate_mechanic(delta, Vector3.ZERO)
		else:
			_bell_peer = 0
		if _bell.held() and not held_before:
			captive.cancel_jump()
			captive.position = _on_deck(_bell.bell_center)
			captive.desired = captive.position
			captive.interrupt_dash()
			captive.clear_combat_pose()

func _hit_lunge(live: Array[Fighter], before: Vector3, after: Vector3) -> void:
	var from := Vector2(before.x, before.z)
	var to := Vector2(after.x, after.z)
	var art: Dictionary = Frost.LUNGES[_frost.phase - 1]
	var source := _guardian
	for actor in live:
		if _frost_hit.has(actor.id):
			continue
		var point := Vector2(actor.position.x, actor.position.z)
		var nearest := from if from.is_equal_approx(to) else Geometry2D.get_closest_point_to_segment(point, from, to)
		if point.distance_squared_to(nearest) <= float(art.width) * float(art.width):
			_frost_hit[actor.id] = true
			if not actor.dodged_this_step:
				actor.frost_clean = false
			_damage(actor, int(art.damage), source, true)

func _strike_bell(actor: Fighter) -> bool:
	if not _bell.bell_marked or _within(actor.position, _bell.bell_center, Bell.BELL_RADIUS):
		return false
	var side := -1
	var reach := 1.68 * 1.68
	for i in Bell.FACES.size():
		var distance := actor.position.distance_squared_to(_bell.face_position(i))
		if distance <= reach:
			side = i
			reach = distance
	if side < 0:
		return false
	var target := _bell.face_position(side)
	var feedback := _bell.strike_face(side)
	if not feedback.is_empty():
		actor.basic_combat_pose(target)
	actor.notify(feedback)
	return not feedback.is_empty()

func snapshot() -> Dictionary:
	var enemy_rows: Array[Dictionary] = []
	for id in _foes:
		var foe := _foes[id]
		var warnings: Array[Vector3] = []
		for marker in foe._warnings:
			if marker.visible:
				warnings.append(marker.global_position - Vector3.UP * 0.13)
		enemy_rows.append({"id": id, "entry": _definitions[id].duplicate(true), "point": foe.position,
			"facing": foe.body.rotation.y, "health": foe.health, "max_health": foe._max_health, "level": foe.level,
			"animation": foe.body.position.y, "windup": foe.windup, "hazards": foe._active_hazards.duplicate(true), "warnings": warnings,
			"rite_phase": foe.rite_phase, "rite_name": foe.rite_name, "rite_afterglow": foe.rite_afterglow})
	var participants: Array[Dictionary] = []
	var fields: Array[Dictionary] = []
	for actor in actors.values():
		for field: Dictionary in actor.spells.field_snapshot():
			field["owner"] = actor.id
			fields.append(field)
		var row := {"id": actor.id, "point": actor.position, "facing": actor.facing, "health": actor.health,
			"max_health": actor.health_cap, "qi": actor.qi, "lantern": actor.lantern, "claimed": actor.claimed,
			"recovery_left": actor.recovery_left,
			"cache_claimed": actor.pine_cache, "pine_ward": actor.pine_ward,
			"notice": actor.notice, "notice_id": actor.notice_id,
			"frost_clean": actor.frost_clean, "held": _held(actor.id), "cooldowns": actor.cooldowns.duplicate(),
			"basic_cooldown": actor.basic_cooldown, "medicine_cooldown": actor.medicine_cooldown}
		row.jump_height = actor.jump_height if actor.jump_left <= 0.0 and actor.dash_left <= 0.0 and not row.held else 0.0
		row.merge(actor.preparation_snapshot(true))
		row.merge(actor.jump_snapshot())
		row.merge(actor.dash_snapshot())
		row.merge(actor.combat_pose_snapshot())
		row.merge(actor.protection_snapshot())
		participants.append(row)
	var state := {"serial": serial, "realm": realm, "rule": rule, "chest": chest, "closed": closed,
		"chest_point": chest_point,
		"enemies": enemy_rows, "participants": participants, "effects": _effects.duplicate(true), "fields": fields,
		"pine_route": pine_route, "pine_cargo": pine_cargo}
	if _frost != null:
		state.frost = _frost.replica_frame()
	if _bell != null:
		state.bell = _bell.replica_frame()
		state.bell.peer = _bell_peer
	return state

func combat_enemies(_peer_id := 0) -> Array[Enemy]:
	var result: Array[Enemy] = []
	result.assign(_foes.values())
	return result

func record_impact(point: Vector3, radius: float, tint: Color) -> void:
	_record_effect({"point": point, "radius": radius, "tint": tint})

func record_sound(point: Vector3, cue: String, is_art := false) -> void:
	_record_effect({"point": point, "sound": cue, "sound_is_art": is_art})

func _record_trace(start: Vector3, finish: Vector3, width: float, tint: Color, style := "", weapon_id := "", caster := 0) -> void:
	var effect := {"trace": true, "point": start, "finish": finish, "width": width, "tint": tint}
	if not style.is_empty():
		effect.projectile = style
	if not weapon_id.is_empty():
		effect.weapon_id = weapon_id
		effect.caster = caster
	_record_effect(effect)

func _record_effect(effect: Dictionary) -> void:
	_effect_id += 1
	effect["id"] = _effect_id
	effect["until"] = _clock + 0.4
	_effects.append(effect)
	if _effects.size() > 30:
		_effects.pop_front()

func hit_enemy(foe: Enemy, damage: int, peer_id := 0) -> void:
	if not is_instance_valid(foe) or foe.health <= 0 or _foes.get(foe.get_meta("arena_id", -1)) != foe:
		return
	if foe == _guardian and _frost != null:
		damage = roundi(damage * _frost.damage_multiplier())
	if damage <= 0:
		return
	var attacker := _living(peer_id)
	if attacker != null:
		attacker.defer_recovery()
	var previous_health := foe.health
	var defeated := foe.hit(damage)
	_record_effect({"point": foe.position, "feedback": "enemy_damage", "amount": previous_health - foe.health})
	if defeated:
		record_sound(foe.position, "foe")
		if foe == _courier:
			pine_cargo = PineCargo.CAUGHT
		if foe.guardian and not chest_point.is_finite():
			chest_point = Data.realm_chest_landing(foe.position, Enemy.PLATFORM_BOUNDS)
			closed = true
		_remove_foe(foe)
		var eligible: Array[int] = []
		for actor: Fighter in actors.values():
			if actor.health > 0.0:
				eligible.append(actor.id)
		if not eligible.is_empty():
			foe_defeated.emit(eligible)

func _spawn(entry: Dictionary) -> Enemy:
	_enemy_count += 1
	var foe := Enemy.new()
	foe.configure_encounter(entry, Data.TRIAL)
	foe.set_meta("arena_id", _enemy_count)
	landscape.add_child(foe)
	foe.struck.connect(_enemy_struck.bind(foe))
	foe.hazards_struck.connect(_enemy_hazards.bind(foe))
	foe.rite_struck.connect(_enemy_rite.bind(foe))
	foe.rite_started.connect(func(): record_sound(foe.position, foe.rite_cue()))
	_foes[_enemy_count] = foe
	_definitions[_enemy_count] = entry.duplicate(true)
	if foe.guardian:
		_guardian = foe
		if _frost != null:
			foe.interrupt_requested.connect(_frost.interrupt_windup)
	return foe

func _remove_foe(foe: Enemy) -> void:
	var id: int = foe.get_meta("arena_id")
	_foes.erase(id)
	_definitions.erase(id)
	if foe == _guardian:
		_guardian = null
		if _frost != null:
			_frost.tick(0.0, null, Data.TRIAL_ENTRY, true)
		if _bell != null:
			_bell.tick(0.0, Data.TRIAL_ENTRY, false)
			_bell_peer = 0
	if foe == _courier:
		_courier = null
	foe.hide()
	foe.queue_free()
	if chest_point.is_finite() and _foes.is_empty() and _chest_seed < 0 and Data.Wishes.TOKEN_NAMES.has(realm):
		_chest_seed = randi()

func _enemy_struck(origin: Vector3, radius: float, damage: int, source: Enemy) -> void:
	for actor in actors.values():
		if actor.health > 0.0 and _within(actor.position, origin, radius):
			_damage(actor, damage, source)

func _enemy_hazards(zones: Array[Dictionary], damage: int, source: Enemy) -> void:
	_apply_hazards(zones, damage, source, false)

func _enemy_rite(zones: Array[Dictionary], damage: int, source: Enemy) -> void:
	_apply_hazards(zones, damage, source, true)

func _apply_hazards(zones: Array[Dictionary], damage: int, source: Enemy, boss_rite: bool) -> void:
	for actor in actors.values():
		if actor.health <= 0.0:
			continue
		var on_floor := Vector3(actor.position.x, Data.TRIAL.y, actor.position.z)
		if source.hits_hazards(zones, on_floor):
			_damage(actor, damage, source, boss_rite)

func _damage(actor: Fighter, damage: int, source: Enemy, boss_rite := false) -> void:
	if actor.health <= 0.0 or damage <= 0:
		return
	if actor.dodged_this_step or actor.dash_left > 0.0:
		actor.defer_recovery()
		return
	if boss_rite and actor.pine_ward and is_instance_valid(source) and source.behavior == "pine_fire":
		actor.pine_ward = false
		actor._combat_feedback("talisman", actor.position)
		return
	actor.defer_recovery()
	if boss_rite and actor.lantern:
		actor.lantern = false
		actor._combat_feedback("lantern_out", actor.position)
	if is_instance_valid(source):
		damage = Data.Frontier.hit_damage(damage, source.level, actor.cultivation_rank + 1)
	var blocked := actor.apply_incoming_damage(damage)
	if actor.health <= 0.0:
		actor.spells.clear()
		actor.cancel_jump()
		actor.interrupt_dash()
		actor.clear_combat_pose()
		actor.recovery_left = 0.0
		return
	actor.check_lotus()
	if blocked > 0.0 and is_instance_valid(source):
		var counter := actor.spells.take_counter()
		if counter > 0:
			record_impact(source.position, 0.82, Color("ffe3af"))
			hit_enemy(source, counter)
	actor.trigger_reactions(not _held(actor.id))

func _held(id: int) -> bool:
	return id == _bell_peer and _bell != null and _bell.held()

func _living(id: int) -> Fighter:
	var member := actors.get(id) as Fighter
	return member if member != null and member.health > 0.0 else null

func _move_actor(actor: Fighter, position: Vector3) -> void:
	var next := _on_deck(position)
	if _frost != null and _frost.blocks_walk(next):
		var coast := Vector3(next.x, next.y, actor.position.z)
		if not _frost.blocks_walk(coast):
			next = coast
		else:
			coast = Vector3(actor.position.x, next.y, next.z)
			if _frost.blocks_walk(coast):
				return
			next = coast
	actor.position = next

static func _nearest(members: Array[Fighter], point: Vector3) -> Fighter:
	var nearest: Fighter
	var distance := INF
	for actor in members:
		if actor.health <= 0.0:
			continue
		var next := point.distance_squared_to(actor.position)
		if next < distance:
			nearest = actor
			distance = next
	return nearest

static func _on_deck(point: Vector3) -> Vector3:
	var bounds := Enemy.PLATFORM_BOUNDS.grow(-0.18)
	var corner := bounds.end
	return Vector3(clampf(point.x, Data.TRIAL.x + bounds.position.x, Data.TRIAL.x + corner.x),
		Data.TRIAL_ENTRY.y, clampf(point.z, Data.TRIAL.z + bounds.position.y, Data.TRIAL.z + corner.y))

static func _within(a: Vector3, b: Vector3, reach: float) -> bool:
	return Vector2(a.x - b.x, a.z - b.z).length_squared() <= reach * reach

static func _decay(left: float, delta: float) -> float:
	var remaining := left - delta
	return remaining if remaining > 0.000001 else 0.0
