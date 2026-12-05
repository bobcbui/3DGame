extends SceneTree
## Optional second mode runs real host and guest processes with -- host|guest <directory> <loopback port>.

const Data := preload("res://games/cultivation/cultivation_data.gd")
const Enemy := preload("res://games/cultivation/cultivation_enemy.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Progress := preload("res://games/cultivation/cultivation_progress.gd")
const Session := preload("res://games/cultivation/cultivation_session.gd")
const CENTER := Data.TRIAL + Vector3(0, 0, -0.45)
const ROOM_STORM_POINT := Data.TRIAL + Vector3(4.2, 0, -3.7)
const HEALTH := 600
const RANK_SCALE := 1.05
const LEVEL_ONE_MASTERY := 1.08
const TIDE_DAMAGE := 32
const CHAIN_DAMAGE := 38

var profile_path := "user://cultivation_field_art_check_%d.json" % OS.get_process_id()
var save_path := profile_path.get_basename() + ".cultivation.json"
var game: Session
var role := ""
var rendezvous := ""
var room_port := 0

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() == 3 and args[0] in ["host", "guest"]:
		role = args[0]
		rendezvous = args[1]
		room_port = args[2].to_int()
	create_timer(60).timeout.connect(func():
		_remove_fixtures()
		push_error("Cultivation field art checks did not complete")
		quit(1)
	)
	call_deferred("_check" if role.is_empty() else "_check_party")

func _check() -> void:
	assert(_seed_old_progress())
	_open_session()
	assert(_assign_and_select_forms())
	assert(_check_star_formation("", 4.025, 36, 2))
	assert(_check_star_formation("focus", 2.1, 52, 1))
	assert(_check_star_formation("shower", 6.3, 31, 3))
	assert(_check_ordinary_chain_and_expiry())
	assert(_check_tide_detonation())
	assert(_check_cancelled_fields())
	assert(_check_weapon_switch())
	assert(_check_tide_runes())
	if DisplayServer.get_name() != "headless":
		assert(await _check_native_cursor())
	assert(await _check_reload())
	assert(DirAccess.remove_absolute(save_path) == OK)
	print("MORPH_CULTIVATION_FIELD_ARTS_OK")
	quit()

func _check_party() -> void:
	assert(_seed_old_progress())
	_open_session()
	assert(_assign_and_select_forms())
	_open_skill("willow_retreat")
	_click("Slot_willow_retreat_3")
	_close_page()
	var awakening := "bamboo_gale" if role == "guest" else "storm_canon"
	_open_skill(awakening)
	_click("Slot_%s_4" % awakening)
	_close_page()
	if role == "host":
		_open_skill("sandseal")
		_click("Slot_sandseal_5")
		_close_page()
		_open_skill("springwell")
		_click("Slot_springwell_6")
	else:
		_open_skill("shadowstep")
		_click("Slot_shadowstep_5")
	_close_page()
	var weapon := "abyss_moon" if role == "guest" else "deep_moon"
	var rune := "stacked" if role == "guest" else "returning"
	_press(KEY_B)
	_click("BagItem_" + weapon)
	_click("Slot_%s_0" % weapon)
	_click("TideRune_%s_%s" % [weapon, rune])
	if role == "guest":
		_click("BagItem_red_spear")
		_click("Slot_red_spear_1")
	_close_page()
	_press(KEY_Z)
	assert(game._tide_rune() == rune)
	if role == "guest":
		_press(KEY_X)
		_open_skill("spear_thrust")
		_click("Slot_spear_thrust_6")
		_close_page()
		_press(KEY_Z)
		assert(game.progress.slots[6].is_empty())
	game.set_physics_process(true)
	_press(KEY_P)
	if role == "host":
		_room_field("PartyPort", str(room_port))
		_click("PartyHostButton")
		assert(game.party.mode == "host")
		_mark("host_ready")
	else:
		assert(await _wait_mark("host_ready"))
		_room_field("PartyAddress", "127.0.0.1:%d" % room_port)
		_click("PartyJoinButton")
	assert(await _wait(func(): return game.party.members.size() == 2 and game.party.mode in ["host", "guest"], "party handshake did not finish"))
	_press(KEY_ESCAPE)
	var guest_id := _guest_id()
	assert(await _check_party_ground(guest_id))
	assert(await _wait(func(): return game.coop.run_id > 0 and game.enemies.size() == 3 \
		and game.coop.frame.get("participants", []).size() == 2, "same arena did not become ready"))
	var aim := Data.TRIAL + Vector3(1.8, 0, 1.4)
	if role == "host":
		assert(await _wait_mark("guest_in_arena"))
		game._cast_slot(1, aim)
		assert(await _wait(func(): return not _room_field_row("tide_pool", 1).is_empty(), "owner tide was not sent in room frame"))
		_mark("host_cast_tide")
		assert(await _wait_mark("guest_cast_chain"))
		assert(not _room_field_row("tide_pool", 1).is_empty())
		assert(await _wait(func(): return not _room_field_row("starfall", guest_id).is_empty(), "guest star was not mirrored to host"))
		var star := _room_field_row("starfall", guest_id)
		assert(star.form == "focus" and is_equal_approx(float(star.radius), 2.1))
		game._cast_slot(2, aim)
		assert(await _wait(func(): return _room_field_row("tide_pool", 1).is_empty(), "owner did not detonate tide"))
		_mark("host_exploded_tide")
		assert(await _wait_mark("guest_listening_storm"))
		assert(await _cast_room_storm())
		assert(await _wait_mark("guest_listening_sandseal"))
		assert(await _cast_room_sandseal())
		assert(await _wait_mark("guest_listening_springwell"))
		assert(await _cast_room_springwell())
		assert(await _wait_mark("guest_done"))
		_press(KEY_P)
		_click("PartyLeaveButton")
	else:
		_mark("guest_in_arena")
		assert(await _wait_mark("host_cast_tide"))
		assert(await _wait(func(): return not _room_field_row("tide_pool", 1).is_empty() \
			and _has_room_effect_near(aim), "remote tide effect was not rendered"))
		var tide := _room_field_row("tide_pool", 1)
		assert(tide.rune == "returning" and is_equal_approx(float(tide.radius), 3.36) and is_equal_approx(float(tide.duration), 7.0))
		assert((tide.point as Vector3).distance_to(aim) < 0.2)
		assert(await _wait(func(): return float(_room_actor_row(guest_id).get("qi", 0.0)) >= 47.0,
			"guest could not ready chain and starfall"))
		game._cast_slot(2, aim)
		assert(await _wait(func(): return float(_room_actor_row(guest_id).get("cooldowns", {}).get("conductive_sigil", 0)) > 0.0,
			"guest chain did not run through authority"))
		assert(not _room_field_row("tide_pool", 1).is_empty())
		game._cast_slot(0, aim)
		_mark("guest_cast_chain")
		assert(await _wait_mark("host_exploded_tide"))
		assert(await _wait(func(): return _room_field_row("tide_pool", 1).is_empty(), "detonated tide remained on guest"))
		_mark("guest_listening_storm")
		assert(await _see_room_storm())
		assert(await _check_guest_realm_switch_and_retreat(guest_id))
		_mark("guest_listening_sandseal")
		assert(await _see_room_sandseal())
		_mark("guest_listening_springwell")
		assert(await _see_room_springwell())
		assert(await _check_guest_base_arts(guest_id))
		_mark("guest_done")
		assert(await _wait(func(): return game.party.mode == "offline" and not game.in_trial, "guest did not exit room"))
	_remove_fixtures()
	print("MORPH_CULTIVATION_FIELD_PARTY_%s_OK" % role.to_upper())
	quit()

func _check_party_ground(guest_id: int) -> bool:
	assert(await _wait(func(): return game.wild.attached and not game.wild.frame.get("actor", {}).is_empty(),
		"ground combat did not attach"))
	if role == "guest":
		var actor := func() -> Dictionary: return game.wild.frame.get("actor", {})
		var before: Vector3 = actor.call().point
		assert(await _check_guest_displacement(actor, 4, 5.95))
		var after: Vector3 = actor.call().point
		var reach := float(Data.SKILLS.tide_echo.reach)
		var aim := game._spell_target(after + Vector3(reach - 0.65, 0, 0), reach)
		assert(absf(aim.x - before.x) > reach + 1.0)
		game._cast_slot(1, aim)
		assert(await _wait(func(): return not _party_field_row(game.wild.frame, "tide_pool", guest_id).is_empty(),
			"ground tide was not accepted by authority"))
		var tide := _party_field_row(game.wild.frame, "tide_pool", guest_id)
		assert((tide.point as Vector3).distance_to(aim) < 0.2)
		_mark("guest_ground_tide")
		assert(await _wait_mark("host_saw_ground_tide"))
		assert(float(_party_field_row(game.wild.frame, "tide_pool", guest_id).get("left", 0.0)) > 0.5)
		_press(KEY_G)
		_click("RealmMode_sand_normal")
		assert(await _wait(func(): return game.coop_trial and game.coop.run_id > 0 and not game.wild.attached,
			"guest did not leave ground combat"))
		_mark("guest_left_ground")
	else:
		assert(await _wait_mark("guest_ground_tide"))
		assert(await _wait(func():
			var tide := _party_field_row(game.wild.frame, "tide_pool", guest_id)
			return not tide.is_empty() and _has_room_effect_near(tide.point),
			"guest ground tide was not rendered"))
		var tide := _party_field_row(game.wild.frame, "tide_pool", guest_id)
		assert(tide.rune == "stacked" and is_equal_approx(float(tide.radius), 2.52))
		_mark("host_saw_ground_tide")
		assert(await _wait_mark("guest_left_ground"))
		assert(await _wait(func(): return game.wild.attached and game._network_spell_fields.is_empty() \
			and _party_field_row(game.wild.frame, "tide_pool", guest_id).is_empty(),
			"ground tide was left behind when its caster entered the realm"))
		_press(KEY_G)
		_click("RealmMode_sand_normal")
	return true

func _check_guest_realm_switch_and_retreat(guest_id: int) -> bool:
	var actor := func() -> Dictionary: return _room_actor_row(guest_id)
	assert(actor.call().weapon == "abyss_moon" and actor.call().slots[6].is_empty())
	_press(KEY_B)
	var equip := _button("Use_red_spear")
	var edit := _button("Slot_red_spear_2")
	assert(equip != null and equip.disabled and edit != null and edit.disabled)
	game.journal.item_requested.emit("red_spear")
	game.journal.loadout_requested.emit("weapon", "red_spear", 2)
	assert(game.progress.held_weapon() == "abyss_moon" and game.progress.weapon_slots[1] == "red_spear")
	_close_page()
	_press(KEY_X)
	assert(await _wait(func(): return actor.call().get("weapon") == "red_spear" \
		and actor.call().get("slots", [])[6] == "spear_thrust", "switched spear bar did not reach arena authority"))
	assert(float(actor.call().cooldowns.get("conductive_sigil", 0.0)) > 0.0)
	assert(await _wait(func(): return float(actor.call().get("cooldowns", {}).get("willow_retreat", 0.0)) <= 0.0 \
		and float(actor.call().get("qi", 0.0)) >= float(Data.SKILLS.willow_retreat.cost + Data.SKILLS.spear_thrust.cost),
		"arena guest could not ready both weapon arts"))
	assert(await _check_guest_displacement(actor, 3, -3.325))
	var landing: Vector3 = actor.call().retreat_point
	game._cast_slot(6, landing + Vector3(4, 0, 0))
	assert(await _wait(func(): return float(actor.call().get("cooldowns", {}).get("spear_thrust", 0.0)) > 0.0,
		"arena authority did not accept the first cast after repositioning"))
	assert((actor.call().point as Vector3).distance_to(landing) < 0.35)
	_press(KEY_Z)
	assert(await _wait(func(): return actor.call().get("weapon") == "abyss_moon" \
		and actor.call().get("slots", [])[6].is_empty(), "switched tide bar did not reach arena authority"))
	return true

func _check_guest_base_arts(guest_id: int) -> bool:
	var actor := func() -> Dictionary: return _room_actor_row(guest_id)
	assert(await _wait(func(): return float(actor.call().get("qi", 0.0)) >= float(Data.SKILLS.shadowstep.cost), "guest could not ready shadowstep"))
	assert(await _check_guest_displacement(actor, 5, 3.24))
	assert(is_zero_approx(float(actor.call().dash_left)))
	_open_skill("guard")
	_click("Slot_guard_3")
	_close_page()
	assert(await _wait(func(): return actor.call().get("slots", [])[3] == "guard" \
		and float(actor.call().qi) >= float(Data.SKILLS.guard.cost), "guard was not ready in the arena"))
	game._cast_slot(3)
	assert(await _wait(func(): return float(actor.call().get("guard_left", 0.0)) > 0.0 and game.journal.guard_status.visible,
		"authoritative guard did not appear in the guest HUD"))
	return true

func _check_guest_displacement(actor: Callable, slot: int, delta_x: float) -> bool:
	var start: Vector3 = actor.call().point
	var revision := int(actor.call().get("retreat_revision", 0))
	game._cast_slot(slot, start + Vector3(4, 0, 0))
	assert(await _wait(func(): return int(actor.call().get("retreat_revision", 0)) > revision,
		"authority did not publish guest displacement"))
	var landing: Vector3 = actor.call().retreat_point
	assert(absf(landing.x - start.x - delta_x) < 0.25 and absf(landing.z - start.z) < 0.20)
	assert(game.player.position.distance_to(landing) < 0.35)
	return true

func _cast_room_storm() -> bool:
	var start: Vector3 = _room_actor_row(1).point
	game._cast_slot(4, ROOM_STORM_POINT)
	assert(await _wait(func(): return float(_room_actor_row(1).get("cooldowns", {}).get("storm_canon", 0.0)) > 0.0,
		"host storm did not enter authority cooldown"))
	var movement := InputEventKey.new()
	movement.keycode = KEY_D
	movement.physical_keycode = KEY_D
	movement.pressed = true
	Input.parse_input_event(movement)
	await create_timer(0.55).timeout
	movement.pressed = false
	Input.parse_input_event(movement)
	assert(((_room_actor_row(1).point as Vector3) - start).length() > 0.45)
	return true

func _see_room_storm() -> bool:
	var pulses: Dictionary[int, float] = {}
	assert(await _wait(func():
		for effect: Dictionary in game.coop.frame.get("effects", []):
			if effect.get("trace", false) or not is_equal_approx(float(effect.get("radius", 0.0)), 3.22):
				continue
			if (effect.point as Vector3).distance_to(ROOM_STORM_POINT) < 0.16:
				pulses[int(effect.id)] = float(effect.until)
		return pulses.size() >= 3, "guest did not see all three fixed host Storm pulses"))
	var times: Array[float] = []
	times.assign(pulses.values())
	times.sort()
	assert(times.size() == 3 and absf(times[1] - times[0] - 0.42) < 0.045)
	assert(absf(times[2] - times[1] - 0.42) < 0.045)
	return true

func _cast_room_sandseal() -> bool:
	assert(await _wait(func(): return float(_room_actor_row(1).get("qi", 0.0)) >= float(Data.SKILLS.sandseal.cost),
		"host could not ready sandseal"))
	var start: Vector3 = _room_actor_row(1).point
	game._cast_slot(5, start + Vector3.FORWARD * 2.65)
	return await _wait(func(): return float(_room_actor_row(1).get("cooldowns", {}).get("sandseal", 0.0)) > 0.0,
		"host sandseal did not enter authority cooldown")

func _see_room_sandseal() -> bool:
	assert(await _wait(func(): return _room_sandseal_phase(0), "all three sand warnings did not appear on guest"))
	var circles := _room_sandseal_rows()
	circles.sort_custom(func(a: Dictionary, b: Dictionary): return a.point.z < b.point.z)
	var spacing := float(Data.SKILLS.sandseal.spacing)
	assert(is_equal_approx((circles[0].point as Vector3).distance_to(circles[1].point), spacing))
	assert(is_equal_approx((circles[1].point as Vector3).distance_to(circles[2].point), spacing))
	assert(await _wait(func(): return _room_sandseal_phase(1), "all three sand impacts did not appear on guest"))
	return await _wait(func(): return _room_sandseal_rows().is_empty(), "expired sand fields remained on guest")

func _room_sandseal_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	for row: Dictionary in game.coop.frame.get("fields", []):
		if row.kind == "sandseal" and int(row.owner) == 1:
			rows.append(row)
	return rows

func _room_sandseal_phase(pulses: int) -> bool:
	var rows := _room_sandseal_rows()
	if rows.size() != 3:
		return false
	for row in rows:
		var view: Node3D = game._network_spell_fields.get("1:%d" % int(row.id))
		if int(row.pulses) != pulses or not is_instance_valid(view) or not view.is_visible_in_tree():
			return false
	return true

func _cast_room_springwell() -> bool:
	assert(await _wait(func(): return float(_room_actor_row(1).get("qi", 0.0)) >= float(Data.SKILLS.springwell.cost),
		"host could not ready springwell"))
	var start: Vector3 = _room_actor_row(1).point
	game._cast_slot(6, start + Vector3.FORWARD * 2.65)
	return await _wait(func(): return not _room_field_row("springwell", 1).is_empty(), "host well field did not reach authority")

func _see_room_springwell() -> bool:
	assert(await _wait(func(): return not _room_field_row("springwell", 1).is_empty(), "guest did not receive host springwell"))
	var well := _room_field_row("springwell", 1)
	var view: Node3D = game._network_spell_fields.get("1:%d" % int(well.id))
	assert(is_instance_valid(view) and view.is_visible_in_tree())
	assert(is_equal_approx(float(well.radius), 1.8) and is_equal_approx(float(well.duration), 4.0))
	assert(await _wait(func(): return int(_room_field_row("springwell", 1).get("pulses", 0)) >= 3,
		"guest did not see third springwell pulse"))
	return await _wait(func(): return _room_field_row("springwell", 1).is_empty(), "expired well remained on guest")

func _seed_old_progress() -> bool:
	assert(Profile.write_record({"format": Progress.FORMAT, "version": 15,
		"items": {"pill": 2, "abyss_moon": 1, "deep_moon": 1, "blade": 1, "red_spear": 1},
		"travel_marker": "way_watch", "xp": 61}, save_path) == OK)
	var old := Progress.new(save_path)
	assert(old.star_form.is_empty() and old.travel_marker == "way_watch" and old.xp == 61)
	for id: String in ["starfall", "tide_echo", "conductive_sigil"]:
		assert(old.learned(id) and old.skill_level(id) == 1)
	return true

func _assign_and_select_forms() -> bool:
	_open_skill("starfall")
	assert(game.progress.star_form.is_empty() and _button("StarForm_standard").button_pressed)
	_click("Slot_starfall_0")
	_click("StarForm_focus")
	assert(game.progress.star_form == "focus" and _button("StarForm_focus").button_pressed)
	game.journal.star_form_requested.emit("invalid_form")
	assert(game.progress.star_form == "focus")
	_close_page()
	_open_skill("tide_echo")
	_click("Slot_tide_echo_1")
	_close_page()
	_open_skill("conductive_sigil")
	_click("Slot_conductive_sigil_2")
	_close_page()
	assert(game.progress.slots.slice(0, 3) == ["starfall", "tide_echo", "conductive_sigil"])
	_press(KEY_F1)
	var field := game.journal.find_child("HelpSearch", true, false) as LineEdit
	field.text = Data.SKILLS.starfall.name
	field.text_changed.emit(field.text)
	assert(_has_label(Data.SKILLS.starfall.name))
	_close_page()
	return true

func _check_star_formation(form: String, radius: float, damage: int, covered: int) -> bool:
	_select_form(form)
	var foes := _place_targets([0.0, 3.1, 5.2, 7.05])
	game._cast_slot(0, CENTER)
	assert(is_equal_approx(game.qi, 100.0 - float(Data.SKILLS.starfall.cost)))
	var field := _one_field("starfall")
	assert(field.form == form and is_equal_approx(float(field.radius), radius))
	assert((field.point as Vector3).distance_to(CENTER) < 0.15)
	assert(_targets_equal(foes, covered, 0))
	_tick(0.54)
	assert(_targets_equal(foes, covered, 0))
	_tick(0.02)
	assert(_targets_equal(foes, covered, damage))
	if form.is_empty():
		_select_form("focus")
		assert(_one_field("starfall").form.is_empty())
	_tick(0.50)
	assert(_targets_equal(foes, covered, damage))
	_tick(0.02)
	assert(_targets_equal(foes, covered, damage * 2))
	_tick(0.50)
	assert(_targets_equal(foes, covered, damage * 2))
	_tick(0.02)
	assert(_targets_equal(foes, covered, damage * 3))
	_tick(0.65)
	assert(_targets_equal(foes, covered, damage * 3))
	assert(_fields_for("starfall").is_empty())
	return true

func _check_ordinary_chain_and_expiry() -> bool:
	var foes := _place_targets([0.0, 2.25, 4.6])
	game._cast_slot(1, CENTER)
	assert(_targets_equal(foes, 2, TIDE_DAMAGE))
	var pool := _one_field("tide_pool")
	assert(is_equal_approx(float(pool.radius), 3.36) and is_equal_approx(float(pool.duration), 5.0))
	assert((pool.point as Vector3).distance_to(CENTER) < 0.15)
	game._cast_slot(2, CENTER + Vector3(-5.2, 0, 3.85))
	assert(_one_field("tide_pool").id == pool.id)
	assert(foes[0].health == HEALTH - TIDE_DAMAGE - CHAIN_DAMAGE)
	assert(foes[1].health == HEALTH - TIDE_DAMAGE - 30 and foes[2].health == HEALTH - 24)
	_tick(0.54)
	assert(foes[0].health == HEALTH - TIDE_DAMAGE - CHAIN_DAMAGE)
	_tick(0.02)
	assert(foes[0].health == HEALTH - TIDE_DAMAGE * 2 - CHAIN_DAMAGE)
	assert(foes[1].health == HEALTH - TIDE_DAMAGE * 2 - 30 and foes[2].health == HEALTH - 24)
	_tick(4.43)
	assert(_one_field("tide_pool").id == pool.id)
	_tick(0.02)
	assert(_fields_for("tide_pool").is_empty())
	return true

func _check_tide_detonation() -> bool:
	var foes := _place_targets([0.0, 2.5, 4.1])
	game._cast_slot(1, CENTER)
	assert(_targets_equal(foes, 2, TIDE_DAMAGE))
	_tick(0.23)
	assert(not _fields_for("tide_pool").is_empty())
	game._cast_slot(2, CENTER)
	assert(_fields_for("tide_pool").is_empty())
	assert(_targets_equal(foes, 2, TIDE_DAMAGE + CHAIN_DAMAGE))
	game._cast_slot(2, CENTER)
	assert(_targets_equal(foes, 2, TIDE_DAMAGE + CHAIN_DAMAGE))
	_tick(0.31)
	assert(_targets_equal(foes, 2, TIDE_DAMAGE + CHAIN_DAMAGE))
	_tick(0.02)
	assert(_targets_equal(foes, 2, TIDE_DAMAGE * 2 + CHAIN_DAMAGE))
	_tick(0.85)
	assert(_targets_equal(foes, 2, TIDE_DAMAGE * 2 + CHAIN_DAMAGE) and _fields_for("tide_pool").is_empty())
	return true

func _check_cancelled_fields() -> bool:
	_place_targets([0.0, 2.5])
	game._cast_slot(0, CENTER)
	game._cast_slot(1, CENTER)
	assert(game.spells.field_snapshot().size() == 2)
	game.journal.travel_requested.emit("home")
	assert(not game.in_trial and game.spells.field_snapshot().is_empty())
	var foes := _place_targets([0.0, 2.5])
	_tick(1.8)
	assert(_targets_equal(foes, 2, 0))
	return true

func _check_weapon_switch() -> bool:
	var foes := _place_targets([0.0, 2.5, 4.1])
	_press(KEY_B)
	_click("BagItem_abyss_moon")
	_click("Slot_abyss_moon_0")
	_click("BagItem_blade")
	_click("Slot_blade_1")
	_close_page()
	_press(KEY_Z)
	assert(game.progress.held_weapon() == "abyss_moon")
	game._cast_slot(1, CENTER)
	var tide_hit := roundi(float(Data.SKILLS.tide_echo.damage) * float(Data.Equipment.weapon("abyss_moon").skill_scale)
		* (1.0 + Data.SKILL_FAMILY_BONUS) * RANK_SCALE * LEVEL_ONE_MASTERY)
	assert(_targets_equal(foes, 2, tide_hit))
	_press(KEY_X)
	assert(game.progress.held_weapon() == "blade")
	game._cast_slot(2, CENTER)
	var spark_hit := roundi(float(Data.SKILLS.conductive_sigil.damage) * float(Data.Equipment.weapon("blade").skill_scale)
		* RANK_SCALE * LEVEL_ONE_MASTERY)
	assert(_targets_equal(foes, 2, tide_hit + spark_hit) and _fields_for("tide_pool").is_empty())
	_tick(0.56)
	assert(_targets_equal(foes, 2, tide_hit * 2 + spark_hit))
	return true

func _check_tide_runes() -> bool:
	assert(_check_v16_rune_fallback())
	game.journal.travel_requested.emit("home")
	assert(game.progress.weapon_rune("abyss_moon").is_empty())
	assert(game.progress.weapon_rune("deep_moon").is_empty())
	assert(not game.progress.set_weapon_rune("blade", "stacked"))
	assert(not game.progress.set_weapon_rune("falling_tide", "stacked"))
	assert(not game.progress.set_weapon_rune("abyss_moon", "unknown_rune"))
	_press(KEY_B)
	assert(_button("PracticeBorrowTide") == null)
	_click("BagItem_deep_moon")
	_click("Slot_deep_moon_1")
	_click("BagItem_abyss_moon")
	_click("TideRune_abyss_moon_returning")
	assert(_button("TideRune_abyss_moon_returning").button_pressed)
	_click("BagItem_deep_moon")
	_click("TideRune_deep_moon_stacked")
	assert(_button("TideRune_deep_moon_stacked").button_pressed)
	_close_page()
	assert(game.progress.weapon_rune("abyss_moon") == "returning")
	assert(game.progress.weapon_rune("deep_moon") == "stacked")
	_press(KEY_X)
	assert(_check_practice_loan())
	assert(_check_owned_rune_drafts())
	return true

func _check_practice_loan() -> bool:
	var items_before := game.progress.items.duplicate(true)
	var record_before := Profile.read_record(save_path)
	_enter_practice_from_map()
	var targets := _place_targets([0.0, 2.4, 3.0, 4.0], false)
	_press(KEY_B)
	_click("PracticeBorrowTide")
	_click("PracticeRune_stacked")
	assert(_button("PracticeRune_stacked").button_pressed)
	var confirm := _button("PracticeConfirmRune")
	assert(confirm != null and confirm.disabled)
	game.journal.practice_rune_confirm_requested.emit()
	_close_page()
	assert(game._effective_weapon() == "falling_tide" and game._tide_rune() == "stacked")
	assert(game.progress.held_weapon() == "deep_moon" and game.progress.count("falling_tide") == 0)
	var hit := roundi(float(Data.SKILLS.tide_echo.damage) * float(Data.Equipment.weapon("falling_tide").skill_scale)
		* (1.0 + Data.SKILL_FAMILY_BONUS) * RANK_SCALE * LEVEL_ONE_MASTERY)
	game._cast_slot(1, CENTER)
	var pool := _one_field("tide_pool")
	assert(pool.rune == "stacked" and is_equal_approx(float(pool.radius), 2.52) and is_equal_approx(float(pool.duration), 5.0))
	assert(_targets_equal(targets, 2, hit))
	_choose_practice_rune("returning")
	assert(game._tide_rune() == "returning" and game.progress.weapon_rune("falling_tide").is_empty())
	assert(Profile.read_record(save_path) == record_before)
	_press(KEY_Z)
	assert(game._effective_weapon() == "abyss_moon" and game._tide_rune() == "returning")
	assert(is_equal_approx(float(_one_field("tide_pool").radius), 2.52))
	_tick(0.25)
	assert(_targets_equal(targets, 2, hit))
	_tick(0.02)
	assert(_targets_equal(targets, 2, hit * 2))
	_tick(4.72)
	assert(_one_field("tide_pool").id == pool.id)
	_tick(0.03)
	assert(_fields_for("tide_pool").is_empty())
	_press(KEY_X)
	var record_after_switch := record_before.duplicate(true)
	record_after_switch.journey_checkpoint.qi = 100.0 - float(Data.SKILLS.tide_echo.cost)
	record_after_switch.journey_checkpoint.cooldowns = {"tide_echo": float(Data.SKILLS.tide_echo.cooldown)}
	assert(Profile.read_record(save_path) == record_after_switch)
	_press(KEY_B)
	_click("PracticeBorrowTide")
	_close_page()
	assert(game._effective_weapon() == "falling_tide" and game._tide_rune() == "returning")
	targets = _place_targets([0.0, 2.4, 3.0, 4.0], false)
	game._cast_slot(1, CENTER)
	pool = _one_field("tide_pool")
	assert(pool.rune == "returning" and is_equal_approx(float(pool.radius), 3.36) and is_equal_approx(float(pool.duration), 7.0))
	assert(_targets_equal(targets, 3, hit))
	_tick(0.54)
	assert(_targets_equal(targets, 3, hit))
	_tick(0.02)
	assert(_targets_equal(targets, 3, hit * 2))
	_tick(6.43)
	assert(_one_field("tide_pool").id == pool.id)
	_tick(0.03)
	assert(_fields_for("tide_pool").is_empty())
	assert(game.progress.items == items_before and Profile.read_record(save_path) == record_after_switch)
	return true

func _check_owned_rune_drafts() -> bool:
	_press(KEY_Z)
	assert(game._effective_weapon() == "abyss_moon" and game._tide_rune() == "returning")
	_choose_practice_rune("stacked")
	assert(game._tide_rune() == "stacked" and game.progress.weapon_rune("abyss_moon") == "returning")
	_press(KEY_X)
	assert(game._effective_weapon() == "deep_moon" and game._tide_rune() == "stacked")
	_choose_practice_rune("returning")
	assert(game._tide_rune() == "returning" and game.progress.weapon_rune("deep_moon") == "stacked")
	_press(KEY_Z)
	assert(game._effective_weapon() == "abyss_moon" and game._tide_rune() == "stacked")
	_press(KEY_B)
	_click("PracticeConfirmRune")
	_close_page()
	assert(game.progress.weapon_rune("abyss_moon") == "stacked")
	_press(KEY_X)
	assert(game._tide_rune() == "returning")
	_press(KEY_B)
	_click("PracticeConfirmRune")
	_close_page()
	assert(game.progress.weapon_rune("deep_moon") == "returning")
	_choose_practice_rune("standard")
	assert(game._tide_rune().is_empty())
	game.journal.travel_requested.emit("home")
	assert(game._tide_rune() == "returning" and game.progress.count("falling_tide") == 0)
	_enter_practice_from_map()
	assert(game._tide_rune() == "returning")
	game.journal.travel_requested.emit("home")
	return true

func _check_v16_rune_fallback() -> bool:
	var legacy_path := save_path + ".v16"
	assert(Profile.write_record({"format": Progress.FORMAT, "version": 16, "star_form": "focus",
		"items": {"deep_moon": 1}, "weapon_slots": ["deep_moon", "", ""], "active_weapon_slot": 0}, legacy_path) == OK)
	var old := Progress.new(legacy_path)
	assert(old.weapon_rune("deep_moon").is_empty() and old.star_form == "focus" and old.held_weapon() == "deep_moon")
	assert(DirAccess.remove_absolute(legacy_path) == OK)
	return true

func _enter_practice_from_map() -> void:
	_press(KEY_M)
	var field := game.journal.find_child("AtlasSearch", true, false) as LineEdit
	assert(game.journal.active_page == "map" and field != null)
	field.text = Data.site("practice").title
	field.text_changed.emit(field.text)
	_click("AtlasDestination_practice")
	var travel := _button("AtlasDetailTravel")
	if travel and travel.is_visible_in_tree():
		travel.pressed.emit()
	assert(game.in_trial and game.active_realm == "practice")

func _choose_practice_rune(rune: String) -> void:
	_press(KEY_B)
	_click("PracticeRune_" + rune)
	_close_page()

func _check_native_cursor() -> bool:
	_place_targets([0.0, 2.5])
	var pixel := game.camera.unproject_position(CENTER)
	root.warp_mouse(pixel)
	await process_frame
	_press(KEY_Q)
	var field := _one_field("starfall")
	assert((field.point as Vector3).distance_to(CENTER) < 0.4)
	var capped := game._spell_target(CENTER + Vector3(130, 12, -130), float(Data.SKILLS.starfall.reach))
	assert(capped.is_finite() and absf(capped.y - Data.TRIAL.y) < 0.25)
	assert(Vector2(capped.x, capped.z).distance_to(game._location()) <= float(Data.SKILLS.starfall.reach) + 0.05)
	return true

func _check_reload() -> bool:
	assert(game.progress.star_form == "shower")
	var former := game
	former.queue_free()
	await former.tree_exited
	_open_session()
	assert(game.progress.star_form == "shower" and game.progress.slots.slice(0, 3) == ["starfall", "tide_echo", "conductive_sigil"])
	assert(game.progress.travel_marker == "way_watch" and game.progress.xp == 61)
	assert(int(Profile.read_record(save_path).version) >= 17 and game.spells.field_snapshot().is_empty())
	assert(game.progress.weapon_rune("abyss_moon") == "stacked" and game.progress.weapon_rune("deep_moon") == "returning")
	assert(game.progress.count("falling_tide") == 0 and game.progress.weapon_rune("falling_tide").is_empty())
	_open_skill("starfall")
	assert(_button("StarForm_shower").button_pressed and not _button("StarForm_standard").button_pressed)
	_close_page()
	return true

func _place_targets(offsets: Array, restart := true) -> Array[Enemy]:
	if restart:
		if game.in_trial:
			game.journal.travel_requested.emit("home")
		game.journal.travel_requested.emit("practice")
	assert(game.in_trial and game.active_realm == "practice")
	for existing in game.enemies.duplicate():
		existing.queue_free()
	game.enemies.clear()
	game._teleport(CENTER + Vector3(0, 0.24, 4.3), 0.0)
	game.qi = 100.0
	game.cooldowns.clear()
	var targets: Array[Enemy] = []
	for index in offsets.size():
		var offset := Vector3(float(offsets[index]), 0.0, 0.0)
		targets.append(game._spawn_foe({"guardian": false, "display_name": "校验木靶 %d" % index,
			"health": HEALTH, "behavior": "practice", "offset": offset}, CENTER))
	return targets

func _targets_equal(targets: Array[Enemy], covered: int, damage: int) -> bool:
	for index in targets.size():
		if targets[index].health != HEALTH - (damage if index < covered else 0):
			return false
	return true

func _tick(delta: float) -> void:
	game.spells.tick(game, delta)

func _fields_for(kind: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for field: Dictionary in game.spells.field_snapshot():
		if field.kind == kind:
			found.append(field)
	return found

func _one_field(kind: String) -> Dictionary:
	var found := _fields_for(kind)
	assert(found.size() == 1, "Missing or repeated field " + kind)
	return found[0]

func _select_form(form: String) -> void:
	_open_skill("starfall")
	_click("StarForm_" + ("standard" if form.is_empty() else form))
	assert(game.progress.star_form == form)
	_close_page()

func _open_skill(id: String) -> void:
	_press(KEY_K)
	assert(game.journal.active_page == "skills")
	var search := game.journal.find_child("SkillSearch", true, false) as LineEdit
	assert(search != null)
	search.text = Data.SKILLS[id].name
	search.text_changed.emit(search.text)
	assert(_button("Slot_" + id + "_0") != null)

func _open_session() -> void:
	game = Session.new()
	game.name = "FieldArtTestSession"
	game.profile_path = profile_path
	game.character_data = Profile.validate({"name": "观星试诀"})
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(game)
	game.set_physics_process(false)

func _guest_id() -> int:
	for id: int in game.party.members:
		if id != 1:
			return id
	return 0

func _room_actor_row(id: int) -> Dictionary:
	for member: Dictionary in game.coop.frame.get("participants", []):
		if int(member.id) == id:
			return member
	return {}

func _room_field_row(kind: String, owner: int) -> Dictionary:
	return _party_field_row(game.coop.frame, kind, owner)

func _party_field_row(frame: Dictionary, kind: String, owner: int) -> Dictionary:
	for entry: Dictionary in frame.get("fields", []):
		if entry.kind == kind and int(entry.owner) == owner:
			return entry
	return {}

func _has_room_effect_near(aim: Vector3) -> bool:
	for node: Node3D in game._network_spell_fields.values():
		if is_instance_valid(node) and node.is_visible_in_tree() and node.global_position.distance_to(aim) < 0.4:
			return true
	return false

func _room_field(id: String, text: String) -> void:
	var field := game.journal.page_content.find_child(id, true, false) as LineEdit
	assert(field != null)
	field.text = text
	field.text_changed.emit(text)

func _mark(name: String) -> void:
	assert(Profile.write_record({}, rendezvous.path_join(name + ".json")) == OK)

func _wait_mark(name: String) -> bool:
	var path := rendezvous.path_join(name + ".json")
	return await _wait(func(): return FileAccess.file_exists(path), "timed out waiting for " + name)

func _wait(check: Callable, message: String) -> bool:
	var deadline := Time.get_ticks_msec() + 10000
	while not check.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	assert(check.call(), "%s: %s" % [role, message])
	return true

func _remove_fixtures() -> void:
	for path: String in [save_path, save_path + ".v16", profile_path.get_basename() + ".party.json"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)

func _button(name: String) -> Button:
	return game.journal.page_content.find_child(name, true, false) as Button

func _click(name: String) -> void:
	var button := _button(name)
	assert(button != null and not button.disabled and button.is_visible_in_tree(), "Cannot click " + name)
	button.pressed.emit()

func _has_label(text: String) -> bool:
	for label: Label in game.journal.page_content.find_children("*", "Label", true, false):
		if text in label.text:
			return true
	return false

func _close_page() -> void:
	_press(KEY_ESCAPE)
	assert(game.journal.active_page.is_empty())

func _press(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = true
	root.push_input(event)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event)
