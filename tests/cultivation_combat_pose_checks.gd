extends SceneTree

const Arena := preload("res://games/cultivation/cultivation_coop_arena.gd")
const Avatar := preload("res://scripts/rigged_avatar.gd")
const Data := preload("res://games/cultivation/cultivation_data.gd")
const Enemy := preload("res://games/cultivation/cultivation_enemy.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Session := preload("res://games/cultivation/cultivation_session.gd")
const DECK := Data.TRIAL
const START := DECK + Vector3(0, 0, 3.75)
const OPEN_GROUND := Vector2(18, 15)
const TARGET_HP := 500
const UPPER := ["J_Bip_C_Spine", "J_Bip_C_Chest", "J_Bip_R_UpperArm", "J_Bip_L_UpperArm",
	"J_Bip_R_LowerArm", "J_Bip_L_LowerArm", "J_Bip_R_Hand", "J_Bip_L_Hand"]
const LOWER := ["J_Bip_C_Hips", "J_Bip_L_UpperLeg", "J_Bip_R_UpperLeg",
	"J_Bip_L_LowerLeg", "J_Bip_R_LowerLeg", "J_Bip_L_Foot", "J_Bip_R_Foot"]

var game: Session

func _initialize() -> void:
	create_timer(55.0, true, false, true).timeout.connect(func():
		push_error("Cultivation combat pose checks did not complete")
		quit(1)
	)
	call_deferred("_check")

func _check() -> void:
	assert(await _check_gait_and_clear())
	Engine.time_scale = 1.35
	game = _mount("动作试客", 0)
	_prepare_weapons(game)
	_press(KEY_Z)
	assert(await _check_simple_attacks())
	assert(await _check_mouse_attack_and_sandbox())
	game.queue_free()
	await game.tree_exited
	Engine.time_scale = 1.0
	assert(await _check_room())
	print("MORPH_CULTIVATION_COMBAT_POSE_OK")
	quit()

func _check_gait_and_clear() -> bool:
	var stage := Node3D.new()
	root.add_child(stage)
	for style: int in [0, 1]:
		var profile := Profile.validate({"name": "步态试模", "bangs": style})
		var control := Avatar.spawn_in_world(stage, profile)
		var active := Avatar.spawn_in_world(stage, profile)
		for frame in 18:
			control.animate(1.0 / 60.0, 3.4)
			active.animate(1.0 / 60.0, 3.4)
		active.play_combat_pose("thrust")
		assert(_kind(active) == "thrust" and is_equal_approx(_remaining(active), 0.28))
		var upper_peak := 0.0
		var spine_peak := 0.0
		var starting_phase := float(active.motion.phase)
		for frame in 8:
			control.animate(1.0 / 60.0, 3.4)
			active.animate(1.0 / 60.0, 3.4)
			var baseline := _pose(control, UPPER)
			var contact := _pose(active, UPPER)
			upper_peak = maxf(upper_peak, _pose_delta(baseline, contact, 2))
			spine_peak = maxf(spine_peak, _pose_delta(baseline, contact, 0, 2))
			assert(_pose_delta(_pose(control, LOWER), _pose(active, LOWER)) < 0.012)
			assert(_hip_position(control).is_equal_approx(_hip_position(active)))
		assert(upper_peak > 0.16 and spine_peak > 0.035, "Combat moved no upper-body joints on rig %d" % style)
		assert(absf(float(active.motion.phase) - starting_phase) > 0.05)
		assert(is_equal_approx(float(active.motion.phase), float(control.motion.phase)))
		assert(active.transform == control.transform)
		active.clear_combat_pose()
		control.animate(1.0 / 60.0, 3.4)
		active.animate(1.0 / 60.0, 3.4)
		assert(_kind(active).is_empty() and _remaining(active) <= 0.0)
		assert(_pose_delta(_pose(control, UPPER), _pose(active, UPPER), 0, 2) < 0.012)
		for frame in 20:
			control.animate(1.0 / 60.0, 3.4)
			active.animate(1.0 / 60.0, 3.4)
		var return_angle := _pose_delta(_pose(control, UPPER), _pose(active, UPPER))
		assert(return_angle < 0.05, "Arm IK did not settle after clearing rig %d (%.3f radians)" % [style, return_angle])
		control.queue_free()
		active.queue_free()
		await process_frame
	stage.queue_free()
	await stage.tree_exited
	return true

func _check_simple_attacks() -> bool:
	game.journal.travel_requested.emit("practice")
	assert(game.active_realm == "practice" and game.practice == null and game.progress.held_weapon() == "blade")
	_remove_enemies()
	assert(await _place(START))
	var target := _spawn(Vector3(0.1, 0, 2.35))
	var avatar := game.character
	var baseline := _pose(avatar, UPPER)
	var origin := game._location()
	_press(KEY_J)
	assert(_kind(avatar) == "slash" and target.health == TARGET_HP - roundi(float(Data.Equipment.weapon("blade").damage) * 1.08))
	var blade_contact := await _capture_pose(avatar, baseline, "slash")
	assert(not blade_contact.is_empty() and game._location().distance_to(origin) < 0.04)
	var active_remaining := _remaining(avatar)
	var damaged_health := target.health
	_press(KEY_J)
	assert(target.health == damaged_health and _remaining(avatar) == active_remaining,
		"Rejected basic input restarted the current action pose")
	assert(await _wait_clear(avatar))
	await _frames(10)
	assert(_pose_delta(baseline, _pose(avatar, UPPER)) < 0.055)

	_press(KEY_X)
	assert(game.progress.held_weapon() == "red_spear")
	game.basic_cooldown = 0.0
	_press(KEY_J)
	assert(_kind(avatar) == "thrust" and damaged_health - target.health == roundi(float(Data.Equipment.weapon("red_spear").damage) * 1.08))
	var spear_contact := await _capture_pose(avatar, baseline, "thrust")
	assert(_pose_delta(blade_contact, spear_contact, 2) > 0.17, "Spear and blade used the same rendered pose")
	assert(await _wait_clear(avatar))

	damaged_health = target.health
	_press(KEY_1)
	assert(_kind(avatar) == "cast" and target.health < damaged_health and float(game.cooldowns.get("spark", 0.0)) > 0)
	var cast_contact := await _capture_pose(avatar, baseline, "cast")
	assert(_pose_delta(spear_contact, cast_contact, 2) > 0.12)
	assert(await _wait_clear(avatar))
	damaged_health = target.health
	_press(KEY_1)
	assert(target.health == damaged_health and _kind(avatar).is_empty(), "Cooldown cast played an action pose")

	_remove_enemies()
	game.basic_cooldown = 0.0
	game.cooldowns.erase("spark")
	_press(KEY_J)
	assert(_kind(avatar) == "thrust" and game.basic_cooldown > 0.0, "A manual swing should play without a target")
	assert(await _wait_clear(avatar))
	_press(KEY_1)
	assert(_kind(avatar).is_empty() and not game.cooldowns.has("spark"), "A missing target spent resources on a target spell")
	_press(KEY_Q)
	assert(game.dash_left > 0.0 and _kind(avatar).is_empty(), "Pure movement played a combat pose")
	assert(await _wait(func(): return game.dash_left <= 0.0, "Dash did not finish"))
	return true

func _check_mouse_attack_and_sandbox() -> bool:
	assert(await _place(START))
	_press(KEY_Z)
	game.basic_cooldown = 0.0
	var target := _spawn(START - DECK + Vector3(0.7, 0, -0.3))
	var avatar := game.character
	var before := game._location()
	var pointer := game.camera.unproject_position(target.position + Vector3.UP * 1.12)
	assert(root.get_visible_rect().has_point(pointer))
	_click(pointer)
	assert(await _wait(func(): return target.health < TARGET_HP, "Left click did not strike the nearby target"))
	assert(_kind(avatar) == "slash" and before.distance_to(game._location()) < 0.05)
	assert(await _wait_clear(avatar))

	_press(KEY_U)
	assert(game.journal.active_page == "practice")
	var sandbox := game.journal.find_child("PracticeModeSandbox", true, false) as Button
	assert(sandbox != null and not sandbox.disabled)
	sandbox.pressed.emit()
	if not game.journal.active_page.is_empty():
		_press(KEY_ESCAPE)
	assert(game.practice != null and game._effective_weapon() == "red_spear")
	_remove_enemies()
	assert(await _place(START))
	target = _spawn(Vector3(0.1, 0, 2.4), "practice_sandbox")
	var baseline := _pose(avatar, UPPER)
	_press(KEY_J)
	assert(_kind(avatar) == "thrust" and target.health == TARGET_HP)
	assert(not (await _capture_pose(avatar, baseline, "thrust")).is_empty())
	assert(int(game.practice.snapshot().hits) == 1)
	assert(await _wait_clear(avatar))

	assert(await _place(DECK + Vector3(0, 0, 6.1)))
	game.basic_cooldown = 0.0
	_press(KEY_J)
	assert(_kind(avatar) == "thrust")
	_press(KEY_F)
	assert(not game.in_trial and _kind(avatar).is_empty() and _remaining(avatar) <= 0.0)
	return true

func _check_room() -> bool:
	game = _mount("PoseGuest", 0)
	_prepare_weapons(game)
	_press(KEY_X)
	var host := _mount("PoseHost", 1)
	host.hide()
	host.set_process_input(false)
	_prepare_weapons(host)
	_press(KEY_Z, host)
	host._ground_teleport(OPEN_GROUND, 0.0)
	await physics_frame
	var socket := PacketPeerUDP.new()
	assert(socket.bind(0, "127.0.0.1") == OK)
	var port := socket.get_local_port()
	socket.close()
	assert(host.party.host_game(port) == OK and game.party.join_game("127.0.0.1:%d" % port) == OK)
	assert(await _wait(func(): return game.party.mode == "guest" and not game.wild.frame.get("actor", {}).is_empty(),
		"Guest did not reach shared ground"))
	var id := game.party.multiplayer.get_unique_id()
	assert(await _wait(func(): return (host.party.remotes.has(id) and game.party.remotes.has(1)
		and host.party.remotes[id].avatar != null and game.party.remotes[1].avatar != null), "Ground avatars were not visible"))
	var guest_on_host := host.party.remotes[id].avatar
	var host_on_guest := game.party.remotes[1].avatar
	await _frames(22)
	assert(await _check_pair_action(game, guest_on_host, KEY_E, "guard"))
	assert(_kind(host.character).is_empty() and game.ward_health > 0.0)
	assert(await _check_pair_action(host, host_on_guest, KEY_E, "guard"))
	assert(_kind(game.character).is_empty() and host.ward_health > 0.0)
	_press(KEY_E)
	await _frames(10)
	assert(_kind(game.character).is_empty() and _kind(guest_on_host).is_empty(),
		"Rejected ground spell replayed on one of the clients")

	host._choose_realm("sand", "")
	assert(await _wait(func(): return host.coop.run_id > 0, "Host did not open a shared arena"))
	_press(KEY_G)
	var select := game.journal.find_child("RealmMode_sand_normal", true, false) as Button
	assert(select != null and not select.disabled)
	select.pressed.emit()
	assert(await _wait(func(): return (game.coop_trial and game.coop.run_id == host.coop.run_id
		and host.coop_teammates.has(id) and game.coop_teammates.has(1)), "Shared actors did not appear"))
	var arena: Arena = host.coop._arenas[host.coop.run_id]
	var fighter: Arena.Fighter = arena.actors[id]
	var target: Enemy = arena.combat_enemies()[0]
	target.position = fighter.position + Vector3.FORWARD * 1.4
	target.center = target.position
	target.health = TARGET_HP
	target.behavior = "practice"
	guest_on_host = host.coop_teammates[id].avatar
	host_on_guest = game.coop_teammates[1].avatar
	await _frames(15)
	assert(await _check_pair_action(game, guest_on_host, KEY_J, "thrust"))
	assert(TARGET_HP - target.health == roundi(float(Data.Equipment.weapon("red_spear").damage) * 1.08))
	var after_spear := target.health
	assert(await _check_pair_action(host, host_on_guest, KEY_J, "slash"))
	assert(after_spear - target.health == roundi(float(Data.Equipment.weapon("blade").damage) * 1.08))
	(arena.actors[id] as Arena.Fighter).basic_cooldown = 2.0
	var after_slash := target.health
	_press(KEY_J)
	await _frames(10)
	assert(target.health == after_slash and _kind(game.character).is_empty() and _kind(guest_on_host).is_empty())
	host.party.leave_game()
	assert(await _wait(func(): return game.party.mode == "offline" and not game.coop_trial, "Guest did not release arena"))
	game.queue_free()
	await game.tree_exited
	host.queue_free()
	await host.tree_exited
	await process_frame
	return true

func _check_pair_action(source: Session, view: Avatar, key: Key, expected: String) -> bool:
	var actor := source.character
	assert(actor.skeleton != view.skeleton and _kind(actor).is_empty() and _kind(view).is_empty())
	var self_idle := _pose(actor, UPPER)
	var view_idle := _pose(view, UPPER)
	var saw_self := false
	var saw_view := false
	_press(key, source)
	assert(_kind(view).is_empty())
	if source.party.mode == "guest":
		assert(_kind(actor).is_empty(), "Guest action played before host confirmation")
	for frame in 80:
		await physics_frame
		if _kind(actor) == expected and _pose_delta(self_idle, _pose(actor, UPPER), 2) > 0.10:
			saw_self = true
		if _kind(view) == expected and _pose_delta(view_idle, _pose(view, UPPER), 2) > 0.10:
			saw_view = true
		if saw_self and saw_view:
			break
	assert(saw_self and saw_view, "Action %s missing own=%s remote=%s" % [expected, saw_self, saw_view])
	assert(await _wait_clear(actor) and await _wait_clear(view))
	return true

func _capture_pose(avatar: Avatar, baseline: Array[Quaternion], expected: String) -> Array[Quaternion]:
	var peak: Array[Quaternion] = []
	var peak_angle := 0.0
	var spine_peak := 0.0
	for frame in 12:
		await physics_frame
		if _kind(avatar).is_empty():
			break
		assert(_kind(avatar) == expected)
		var sample := _pose(avatar, UPPER)
		var arms := _pose_delta(baseline, sample, 2)
		spine_peak = maxf(spine_peak, _pose_delta(baseline, sample, 0, 2))
		if arms > peak_angle:
			peak = sample
			peak_angle = arms
		if peak_angle > 0.17 and spine_peak > 0.035:
			break
	assert(peak_angle > 0.16 and spine_peak > 0.03, "No rendered torso/arm movement for %s" % expected)
	return peak

func _pose(avatar: Avatar, bones: Array) -> Array[Quaternion]:
	var result: Array[Quaternion] = []
	for name: String in bones:
		var index := avatar.skeleton.find_bone(name)
		assert(index >= 0, name)
		result.append(avatar.skeleton.get_bone_pose_rotation(index))
	return result

func _pose_delta(left: Array[Quaternion], right: Array[Quaternion], begin := 0, end := -1) -> float:
	var greatest := 0.0
	for index in range(begin, left.size() if end < 0 else end):
		greatest = maxf(greatest, 2.0 * acos(clampf(absf(left[index].dot(right[index])), 0.0, 1.0)))
	return greatest

func _hip_position(avatar: Avatar) -> Vector3:
	return avatar.skeleton.get_bone_pose_position(avatar.skeleton.find_bone("J_Bip_C_Hips"))

func _remaining(avatar: Avatar) -> float:
	return float(avatar.motion.combat.remaining)

func _kind(avatar: Avatar) -> String:
	return str(avatar.motion.combat.kind)

func _wait_clear(avatar: Avatar) -> bool:
	return await _wait(func(): return _kind(avatar).is_empty() and _remaining(avatar) <= 0.0,
		"Combat action did not return to locomotion")

func _prepare_weapons(session: Session) -> void:
	session.progress.skill_levels["talisman_mastery"] = 1
	session.progress.skill_levels["spear_mastery"] = 1
	session.progress.items["blade"] = 1
	session.progress.items["red_spear"] = 1
	session.progress.weapon_slots.assign(["blade", "red_spear", ""])

func _mount(title: String, bangs: int) -> Session:
	var session := Session.new()
	session.profile_path = ""
	session.character_data = Profile.validate({"name": title, "bangs": bangs})
	session.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(session)
	assert(session.progress.path.is_empty() and session.settings.settings_path.is_empty())
	return session

func _spawn(offset: Vector3, encounter := "") -> Enemy:
	return game._spawn_foe({"offset": offset, "guardian": false, "health": TARGET_HP,
		"display_name": "动作测试木靶", "behavior": "practice", "encounter": encounter})

func _remove_enemies() -> void:
	for foe: Enemy in game.enemies:
		foe.queue_free()
	game.enemies.clear()

func _place(point: Vector3) -> bool:
	game.pitch = 0.46
	game.distance = 7.65
	game._teleport(point + Vector3.UP * 0.24, 0.0)
	assert(await _wait(game.player.is_on_floor, "Player did not settle on arena floor"))
	await _frames(13)
	return true

func _wait(check: Callable, failure: String) -> bool:
	for frame in 170:
		if check.call():
			return true
		await physics_frame
	push_error(failure)
	return false

func _frames(count: int) -> void:
	for frame in count:
		await physics_frame

func _press(key: Key, receiver: Session = null) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = down
		if receiver == null or receiver == game:
			root.push_input(event, true)
		else:
			receiver._input(event)

func _click(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion, true)
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		root.push_input(event, true)
