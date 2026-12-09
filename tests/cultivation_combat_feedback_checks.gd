extends SceneTree

const Arena := preload("res://games/cultivation/cultivation_coop_arena.gd")
const Data := preload("res://games/cultivation/cultivation_data.gd")
const Enemy := preload("res://games/cultivation/cultivation_enemy.gd")
const Feedback := preload("res://games/cultivation/cultivation_combat_feedback.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Session := preload("res://games/cultivation/cultivation_session.gd")
const WildArena := preload("res://games/cultivation/cultivation_wild_arena.gd")
const REALM := "sand"
const OPEN_GROUND := Vector2(18, 15)
const TARGET_HP := 500

func _initialize() -> void:
	create_timer(42.0, true, false, true).timeout.connect(func():
		push_error("Cultivation combat feedback checks did not complete")
		quit(1)
	)
	call_deferred("_check")

func _check() -> void:
	var game := _mount("飘字试客")
	assert(_check_help(game))
	assert(await _check_solo(game))
	assert(_check_practice(game))
	game.queue_free()
	await game.tree_exited
	assert(await _check_room())
	print("MORPH_CULTIVATION_COMBAT_FEEDBACK_OK")
	quit()

func _check_help(game: Session) -> bool:
	_press(game, KEY_F1)
	assert(game.journal.active_page == "help")
	var search := game.journal.find_child("HelpSearch", true, false) as LineEdit
	assert(search != null)
	for query: String in ["战斗飘字", "伤害数字"]:
		search.text = query
		search.text_changed.emit(query)
		assert(game.journal.page_content.find_children("*", "Label", true, false).any(
			func(label: Label): return "战斗飘字" in label.text), "Help did not find " + query)
	search.text = "护盾持续"
	search.text_changed.emit(search.text)
	assert(game.journal.page_content.find_children("*", "Label", true, false).any(
		func(label: Label): return "护盾" in label.text and "减伤" in label.text))
	_press(game, KEY_ESCAPE)
	return game.journal.active_page.is_empty()

func _check_solo(game: Session) -> bool:
	_go_to_realm(game, "lantern")
	assert(await _wait(game.player.is_on_floor, "Solo player did not settle on the deck"))
	game.set_physics_process(false)
	assert(_protection_is(game, 0, false))
	var foe := _stage_foe(game.enemies[0], game.player.position)
	var simple_damage := int(Data.Equipment.weapon("").damage)
	assert(_count(game) == 0)
	_press(game, KEY_J)
	assert(foe.health == TARGET_HP - simple_damage)
	assert(_expect(game, "enemy_damage", simple_damage, foe.position))
	_press(game, KEY_J)
	assert(_count(game) == 1, "Rejected basic attack displayed damage")
	var mark := _matching(game, "enemy_damage")[0] as Node3D
	var caption := mark.get_node("Label") as Label3D
	var initial_height := caption.global_position.y
	await create_timer(0.18).timeout
	assert(is_instance_valid(caption) and caption.global_position.y > initial_height)
	await create_timer(0.88).timeout
	assert(_count(game) == 0, "A combat label failed to expire")
	foe.health = 3
	game.basic_cooldown = 0.0
	var fallen_at := foe.position
	_press(game, KEY_J)
	assert(foe.health == 0 and _expect(game, "enemy_damage", 3, fallen_at))
	_layer(game).clear()

	var full := float(game.progress.max_health())
	game.health = full - 7.0
	_press(game, KEY_R)
	assert(game.health == full and _expect(game, "heal", 7, game.player.position))
	game.cooldowns.erase("restore")
	_press(game, KEY_R)
	assert(_count(game) == 1, "Healing at full health generated a second mark")
	_layer(game).clear()

	foe = game.enemies[0]
	var point := game.player.position
	_press(game, KEY_E)
	assert(game.ward_health == 30.0 and _count(game) == 0)
	assert(_protection_is(game, 30, false))
	assert("5.0 秒" in _ward_status(game).text)
	var shell := game.protection_view.get_node("WardShell") as MeshInstance3D
	var material := shell.material_override as StandardMaterial3D
	var full_alpha := material.albedo_color.a
	assert(shell.mesh.get_aabb().position.y >= 0.0 and shell.mesh.get_aabb().end.y < 0.8)
	foe.struck.emit(point, 1.0, 12)
	assert(game.health == full and game.ward_health == 18.0)
	assert(_protection_is(game, 18, false))
	assert(material.albedo_color.a > 0.0 and material.albedo_color.a < full_alpha)
	assert(_expect(game, "absorb", 12, point) and _count(game) == 1)
	_layer(game).clear()
	foe.struck.emit(point, 1.0, 24)
	assert(game.health == full - 6.0 and game.ward_health == 0.0)
	assert(_protection_is(game, 0, false))
	assert(_expect(game, "absorb", 18, point) and _expect(game, "player_damage", 6, point))
	assert(_expect(game, "shield_break", 0, point) and _count(game) == 3)
	var lanes: Array[int] = []
	for current: Node in _layer(game).get_children():
		var lane := int(current.get_meta("lane"))
		assert(lane not in lanes, "The three shield outcomes overlapped in one presentation lane")
		lanes.append(lane)
	_layer(game).clear()

	var pills := game.progress.count("pill")
	assert(pills > 0)
	game.progress.medicine_slots.assign(["pill", "", ""])
	_press(game, KEY_5)
	assert(game.health == full and game.progress.count("pill") == pills - 1 and _expect(game, "heal", 6, point))
	_layer(game).clear()
	_press(game, KEY_1)
	assert(game.spells.guard_left > 0.0)
	assert(_protection_is(game, 0, true))
	assert("2.8 秒" in _guard_status(game).text)
	foe.struck.emit(point, 1.0, 20)
	assert(game.health == full - 5.0 and _expect(game, "player_damage", 5, point))
	_layer(game).clear()
	game.qi = 100.0
	_press(game, KEY_Q)
	assert(game.dash_left > 0.0)
	game._apply_enemy_damage(100, game.realm_guardian, true)
	assert(game.health == full - 5.0 and _count(game) == 0 and game.oath_lit, "A dodged rite generated feedback")
	game._cancel_directional_dash()
	game._apply_enemy_damage(4, game.realm_guardian, true)
	assert(game.health == full - 6.0 and not game.oath_lit)
	assert(_expect(game, "lantern_out", 0, point) and _expect(game, "player_damage", 1, point))
	_exit_realm(game)
	assert(not game.in_trial and _count(game) == 0)

	game.journal.realm_rule_requested.emit(Data.PINE_CAMP, "")
	game._teleport(Data.TRIAL + Data.PINE_CAPTIVE + Vector3.UP * 0.22, 0.0)
	_press(game, KEY_F)
	assert(game.pine_ward and is_instance_valid(game.realm_guardian))
	var before := game.health
	game._apply_enemy_damage(20, game.realm_guardian, true)
	assert(game.health == before and not game.pine_ward)
	assert(_expect(game, "talisman", 0, game.player.position) and _count(game) == 1)
	_exit_realm(game)
	assert(_count(game) == 0, "A mark survived solo realm exit")
	assert(_check_expiry_and_recast(game))
	return true

func _check_expiry_and_recast(game: Session) -> bool:
	# Advance the real session clock in an empty field, clear of enemy windups.
	game._ground_teleport(OPEN_GROUND, 0.0)
	game.qi = 100.0
	game.cooldowns.erase("barrier")
	game.cooldowns.erase("guard")
	var view_id := game.protection_view.get_instance_id()
	_press(game, KEY_E)
	_press(game, KEY_1)
	assert(_protection_is(game, 30, true))
	game._physics_process(2.81)
	assert(_protection_is(game, 30, false))
	assert("2.2 秒" in _ward_status(game).text)
	game._physics_process(2.20)
	assert(game.ward_health == 0.0 and game.ward_left == 0.0 and _protection_is(game, 0, false))
	_press(game, KEY_E)
	assert(_protection_is(game, 0, false), "An expired shield reappeared while its art was cooling down")
	game._physics_process(3.01)
	_press(game, KEY_E)
	assert(_protection_is(game, 30, false))
	assert(game.protection_view.get_instance_id() == view_id, "Recast replaced the persistent visual node")
	game._physics_process(5.01)
	assert(_protection_is(game, 0, false))
	game._physics_process(3.01)
	game.qi = 100.0
	_press(game, KEY_E)
	_press(game, KEY_1)
	assert(_protection_is(game, 30, true))
	game.journal.travel_requested.emit("home")
	return _protection_is(game, 0, false)

func _check_practice(game: Session) -> bool:
	game.journal.travel_requested.emit("practice")
	_press(game, KEY_U)
	_click_button(game, "PracticeModeSandbox")
	if not game.journal.active_page.is_empty():
		_press(game, KEY_ESCAPE)
	assert(game.practice != null and not game.enemies.is_empty())
	assert(_protection_is(game, 0, false))
	var foe := _stage_foe(game.enemies[0], game.player.position)
	var coins := game.progress.spirit_stones
	var xp := game.progress.xp
	var defeated := game.progress.defeated
	var damage := roundi(float(Data.Equipment.weapon(game._effective_weapon()).damage) * game._combat_damage_scale())
	_press(game, KEY_J)
	assert(foe.health == TARGET_HP and _expect(game, "enemy_damage", damage, foe.position))
	var record := game.practice.snapshot()
	assert(record.hits == 1 and int(record.damage) == damage)
	assert(game.progress.spirit_stones == coins and game.progress.xp == xp and game.progress.defeated == defeated)
	game.practice.assign_skill(1, "barrier")
	game.practice.assign_skill(3, "guard")
	_press(game, KEY_E)
	_press(game, KEY_1)
	assert(_protection_is(game, 30, true), "Practice did not display real protection casts")
	_exit_realm(game)
	assert(not game.in_trial and _count(game) == 0 and _protection_is(game, 0, false))
	return true

func _check_room() -> bool:
	var guest := _mount("访客试字")
	var host := _mount("房主试字", true)
	host._ground_teleport(OPEN_GROUND, 0.0)
	var port := _port()
	assert(host.party.host_game(port) == OK and guest.party.join_game("127.0.0.1:%d" % port) == OK)
	assert(await _wait(func(): return guest.party.mode == "guest" and not guest.wild.frame.get("actor", {}).is_empty(),
		"Ground authority did not register the guest"))
	var guest_id := guest.party.multiplayer.get_unique_id()
	var ground: WildArena = host.wild._arena
	var hunter: WildArena.Hunter = ground.actors[guest_id]
	hunter.health = hunter.health_cap - 9
	hunter.recovery_left = 6.0
	assert(await _wait(func(): return is_equal_approx(guest.health, hunter.health),
		"Guest did not receive authoritative ground health"))
	_press(guest, KEY_R)
	assert(await _wait(func(): return _matching(guest, "heal").size() == 1 and _matching(host, "heal").size() == 1,
		"Ground heal feedback did not reach both viewers"))
	assert(guest.health == hunter.health_cap and _expect(guest, "heal", 9, hunter.position) and _expect(host, "heal", 9, hunter.position))
	assert(_frame_has(guest.wild.frame, "heal", 9))
	await _frames(9)
	assert(_matching(guest, "heal").size() == 1 and _matching(host, "heal").size() == 1, "Ground snapshots duplicated a heal")
	_press(guest, KEY_E)
	_press(guest, KEY_1)
	assert(await _wait(func(): return (_protection_is(guest, 30, true)
		and _remote_protection(host.party.remotes.get(guest_id), true, true)), "Ground protection did not reach the host's remote avatar"))
	var world_row: Dictionary = host.wild.frame.combat_poses[guest_id]
	assert(world_row.ward_health == 30.0 and world_row.ward_left > 0.0 and world_row.guard_left > 0.0)
	assert(_protection_is(host, 0, false), "A teammate's protection appeared on the host HUD")
	var ground_avatar: Node3D = host.party.remotes[guest_id]

	_go_to_realm(host)
	_go_to_realm(guest)
	assert(await _wait(func(): return (guest.coop.run_id > 0 and guest.coop.run_id == host.coop.run_id
		and host.coop_teammates.has(guest_id) and guest.coop_teammates.has(1)), "Two players did not enter the same shared realm"))
	assert(_count(host) == 0 and _count(guest) == 0, "Ground feedback survived the scene transition")
	assert(_protection_is(guest, 0, false))
	assert(not is_instance_valid(ground_avatar) or not ground_avatar.is_visible_in_tree())
	assert(_remote_protection(host.coop_teammates[guest_id], false, false), "Ground protection leaked to a fresh arena member")
	var arena: Arena = host.coop._arenas[host.coop.run_id]
	var fighter: Arena.Fighter = arena.actors[guest_id]
	for candidate: Enemy in arena.combat_enemies():
		candidate.behavior = "practice"
	var foe := _stage_foe(arena.combat_enemies()[0], fighter.position)
	await _frames(6)
	var damage := int(Data.Equipment.weapon("").damage)
	_press(guest, KEY_J)
	assert(await _wait(func(): return _matching(guest, "enemy_damage").size() == 1 and _matching(host, "enemy_damage").size() == 1,
		"Shared arena basic hit did not replicate its feedback"))
	assert(foe.health == TARGET_HP - damage)
	assert(_expect(guest, "enemy_damage", damage, foe.position) and _expect(host, "enemy_damage", damage, foe.position))
	assert(_frame_has(guest.coop.frame, "enemy_damage", damage))
	await _frames(8)
	assert(_matching(guest, "enemy_damage").size() == 1 and _matching(host, "enemy_damage").size() == 1)

	fighter.cooldowns.erase("barrier")
	fighter.cooldowns.erase("guard")
	assert(await _wait(func(): return not guest.cooldowns.has("barrier") and not guest.cooldowns.has("guard"),
		"Guest did not receive the arena's ready protection arts"))
	_press(guest, KEY_E)
	assert(await _wait(func(): return fighter.ward_health == 30.0, "Shared shield did not take effect"))
	assert(await _wait(func(): return (_protection_is(guest, 30, false)
		and _remote_protection(host.coop_teammates[guest_id], true, false)), "Arena shield did not reach both viewers"))
	arena._damage(fighter, 37, foe)
	assert(await _wait(func(): return _matching(guest, "shield_break").size() == 1 and _matching(host, "shield_break").size() == 1,
		"Shared shield break did not replicate"))
	assert(await _wait(func(): return (_protection_is(guest, 0, false)
		and _remote_protection(host.coop_teammates[guest_id], false, false)), "Broken arena shield remained on a viewer"))
	assert(guest.health == fighter.health and fighter.health == fighter.health_cap - 7)
	for viewer: Session in [host, guest]:
		assert(_expect(viewer, "absorb", 30, fighter.position))
		assert(_expect(viewer, "player_damage", 7, fighter.position))
		assert(_expect(viewer, "shield_break", 0, fighter.position))
	assert(await _wait(func(): return guest.qi >= Data.SKILLS.guard.cost, "Guest did not regenerate enough qi for guard"))
	_press(guest, KEY_1)
	assert(await _wait(func(): return fighter.spells.guard_left > 0.0, "Host did not accept the arena guard cast"))
	assert(await _wait(func(): return (_protection_is(guest, 0, true)
		and _remote_protection(host.coop_teammates[guest_id], false, true)), "Arena guard did not reach both viewers"))
	var arena_avatar: WeakRef = weakref(host.coop_teammates[guest_id])
	_exit_realm(guest)
	assert(not guest.in_trial and _count(guest) == 0 and host.in_trial)
	assert(_protection_is(guest, 0, false))
	assert(await _wait(_view_gone.bind(arena_avatar), "Exited participant kept its arena guard visible"))
	assert(await _wait(func(): return (host.wild._arena.actors.has(guest_id)
		and int(guest.wild.frame.get("actor", {}).get("combat_pose_scope", -1)) == guest.party.teleport_revision()),
		"Guest did not resume ground authority in the new world scope"))
	await _frames(26)
	assert(_count(guest) == 0, "Old arena feedback returned on ground")
	var resumed: WildArena.Hunter = host.wild._arena.actors[guest_id]
	resumed.health = resumed.health_cap - 7
	resumed.qi = 100.0
	resumed.recovery_left = 6.0
	resumed.cooldowns.erase("restore")
	resumed.cooldowns.erase("barrier")
	assert(await _wait(func(): return (guest.health == resumed.health and not guest.cooldowns.has("restore")
		and not guest.cooldowns.has("barrier") and guest.qi >= Data.SKILLS.barrier.cost + Data.SKILLS.restore.cost),
		"Guest did not receive the resumed ground vitals"))
	_press(guest, KEY_E)
	_press(guest, KEY_R)
	assert(await _wait(func(): return _matching(guest, "heal").size() == 1,
		"No active ground mark to test on room closure"))
	assert(await _wait(func(): return _protection_is(guest, 30, false), "No active shield to test on room closure"))
	host.party.leave_game()
	assert(await _wait(func(): return guest.party.mode == "offline", "Test room did not close"))
	assert(_count(guest) == 0, "Active feedback survived the guest's return after room closure")
	assert(_protection_is(guest, 0, false), "Active shield survived the guest's return after room closure")
	guest.queue_free()
	host.queue_free()
	await process_frame
	await process_frame
	return true

func _mount(title: String, background := false) -> Session:
	var game := Session.new()
	game.profile_path = ""
	game.character_data = Profile.validate({"name": title})
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(game)
	assert(game.progress.path.is_empty() and game.settings.settings_path.is_empty())
	assert(game.progress.assign("restore", 2))
	assert(game.progress.learn("guard"))
	assert(game.progress.assign("guard", 3))
	if background:
		game.hide()
		game.set_process_input(false)
	return game

func _go_to_realm(game: Session, rule := "normal") -> void:
	_press(game, KEY_G)
	assert(game.journal.active_page == "challenges")
	_click_button(game, "RealmMode_%s_%s" % [REALM, rule])

func _exit_realm(game: Session) -> void:
	# Stage the actor at the actual exit without clearing the combat presentation.
	game.player.position = Data.TRIAL_EXIT + Vector3.UP * 0.22
	game.player.velocity = Vector3.ZERO
	_press(game, KEY_F)

func _stage_foe(foe: Enemy, player: Vector3) -> Enemy:
	foe.position = Vector3(player.x, Data.TRIAL.y, player.z - 1.2)
	foe.center = foe.position
	foe.health = TARGET_HP
	return foe

func _protection_is(game: Session, ward: int, guard: bool) -> bool:
	var view := game.protection_view
	var ward_label := _ward_status(game)
	var guard_label := _guard_status(game)
	var status := game.journal.find_child("ProtectionStatus", true, false) as Control
	assert(view != null and view.get_parent() == game.player and status != null)
	assert(view.position.length() < 0.03, "The protection anchor was detached from the actor")
	return (_protection_view(view, ward > 0, guard) and ward_label.visible == (ward > 0)
		and (ward <= 0 or "护盾 %d 点" % ward in ward_label.text) and guard_label.visible == guard
		and status.visible == (ward > 0 or guard))

func _remote_protection(actor: Variant, ward: bool, guard: bool) -> bool:
	if not is_instance_valid(actor):
		return false
	var view := (actor as Node3D).get_node_or_null("ProtectionView") as Node3D
	return view != null and view.get_parent() == actor and _protection_view(view, ward, guard)

func _view_gone(reference: WeakRef) -> bool:
	var view := reference.get_ref() as Node3D
	return view == null or not view.is_visible_in_tree()

func _protection_view(view: Node3D, ward: bool, guard: bool) -> bool:
	var shell := view.get_node_or_null("WardShell") as Node3D
	var ring := view.get_node_or_null("GuardRing") as Node3D
	return shell != null and ring != null and shell.visible == ward and ring.visible == guard

func _ward_status(game: Session) -> Label:
	return game.journal.find_child("WardStatus", true, false) as Label

func _guard_status(game: Session) -> Label:
	return game.journal.find_child("GuardStatus", true, false) as Label

func _layer(game: Session) -> Feedback:
	assert(game.combat_feedback != null and game.combat_feedback.name == "CombatFeedback")
	return game.combat_feedback

func _count(game: Session) -> int:
	return _layer(game).active_count()

func _matching(game: Session, kind: String) -> Array[Node]:
	return _layer(game).find_children("Feedback_" + kind + "_*", "Node3D", false, false).filter(
		func(node: Node): return not node.is_queued_for_deletion() and node.get_meta("kind", "") == kind)

func _expect(game: Session, kind: String, amount: int, at: Vector3) -> bool:
	var marks := _matching(game, kind)
	assert(marks.size() == 1, "Expected one %s mark, found %d" % [kind, marks.size()])
	var mark := marks[0] as Node3D
	assert(int(mark.get_meta("amount")) == amount, "%s showed %s instead of %d" % [kind, mark.get_meta("amount"), amount])
	var anchor: Vector3 = mark.get_meta("anchor")
	assert(Vector2(anchor.x, anchor.z).distance_to(Vector2(at.x, at.z)) < 0.15)
	var glyph := mark.get_node("Label") as Label3D
	assert(glyph != null and glyph.visible and glyph.billboard == BaseMaterial3D.BILLBOARD_ENABLED)
	match kind:
		"enemy_damage":
			assert(glyph.text == str(amount))
		"player_damage":
			assert(glyph.text == "−%d" % amount)
		"heal":
			assert(glyph.text == "+%d" % amount)
		"absorb":
			assert("吸收" in glyph.text and str(amount) in glyph.text)
		"shield_break":
			assert("破裂" in glyph.text)
		"talisman":
			assert("符" in glyph.text)
		"lantern_out":
			assert(glyph.text == "护灯熄灭")
	return true

func _frame_has(frame: Dictionary, kind: String, amount: int) -> bool:
	return frame.get("effects", []).any(func(row: Dictionary):
		return row.get("feedback", "") == kind and int(row.get("amount", -1)) == amount)

func _click_button(game: Session, id: String) -> void:
	var button := game.journal.find_child(id, true, false) as Button
	assert(button != null and not button.disabled, id)
	button.pressed.emit()

func _press(game: Session, key: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = down
		if game.is_visible_in_tree():
			root.push_input(event, true)
		else:
			game._input(event)

func _port() -> int:
	var socket := PacketPeerUDP.new()
	assert(socket.bind(0, "127.0.0.1") == OK)
	var port := socket.get_local_port()
	socket.close()
	return port

func _wait(check: Callable, message: String) -> bool:
	for frame in 220:
		if check.call():
			return true
		await physics_frame
	push_error(message)
	return false

func _frames(count: int) -> void:
	for frame in count:
		await physics_frame
