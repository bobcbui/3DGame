extends SceneTree

const Data := preload("res://games/cultivation/cultivation_data.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Session := preload("res://games/cultivation/cultivation_session.gd")
const WildArena := preload("res://games/cultivation/cultivation_wild_arena.gd")
const CITY := "snow"
const PREJOIN := Vector2(18.0, 15.0)
const PREJOIN_YAW := 0.38
const TABLE_YAW := 0.57

var guest: Session
var host: Session
var arena: WildArena
var member := 0
var hunter: WildArena.Hunter
var table_landing: Vector2

func _initialize() -> void:
	create_timer(48.0, true, false, true).timeout.connect(func():
		push_error("Cultivation online practice checks did not complete")
		quit(1)
	)
	call_deferred("_check")

func _check() -> void:
	assert(await _open_room())
	assert(_check_help())
	assert(await _check_rejections_and_travel())
	assert(await _check_frozen_practice())
	assert(await _check_cancel_and_disconnect())
	assert(await _check_host_practice())
	host.queue_free()
	guest.queue_free()
	await process_frame
	await process_frame
	print("MORPH_CULTIVATION_ONLINE_PRACTICE_OK")
	quit()

func _open_room() -> bool:
	guest = _mount("联机试法访客")
	host = _mount("联机试法房主", true)
	var table := Data.Cities.practice_point(CITY)
	table_landing = table + Vector2(0.0, -0.80)
	guest._ground_teleport(PREJOIN, PREJOIN_YAW)
	host._ground_teleport(Vector2(18.0, 16.7), 0.0)
	await _frames(4)
	var port := _port()
	assert(host.party.host_game(port) == OK and guest.party.join_game("127.0.0.1:%d" % port) == OK)
	assert(await _wait(func(): return guest.party.mode == "guest" and not guest.wild.frame.get("actor", {}).is_empty(),
		"Guest did not register for Wild authority"))
	member = guest.party.multiplayer.get_unique_id()
	arena = host.wild._arena
	assert(await _wait(func(): return arena.actors.has(member) and _remote_visible(host, member),
		"Guest did not appear in the room"))
	hunter = arena.actors[member]
	assert(guest.progress.xp == 0 and guest.progress.realm_clears.is_empty())
	assert(guest.progress.station_book.bounty_camp.is_empty())
	return guest._city_practice_origin().is_empty()

func _check_help() -> bool:
	_press(KEY_F1)
	assert(guest.journal.active_page == "help")
	var search := guest.journal.find_child("HelpSearch", true, false) as LineEdit
	assert(search != null)
	search.text = "同游试法"
	search.text_changed.emit(search.text)
	var entries := guest.journal.page_content.find_children("*", "Label", true, false)
	assert(entries.any(func(entry: Label): return "九城试法台" in entry.text))
	assert(entries.any(func(entry: Label): return "房主" in entry.text))
	_press(KEY_F1)
	return guest.journal.active_page.is_empty()

func _check_rejections_and_travel() -> bool:
	_press(KEY_F)
	assert(not guest.in_trial and guest.practice == null)
	var denied: Array[String] = []
	var on_denied := func(message: String): denied.append(message)
	guest.wild.practice_denied.connect(on_denied)
	assert(not guest.wild.request_practice("missing_city"))
	assert(not guest.wild.practice_pending and not arena.practice_suspended(member))
	assert(guest.wild.request_practice(CITY) and guest.wild.practice_pending)
	assert(await _wait(func(): return denied.size() == 1, "Host did not refuse a distant practice request"))
	assert(not guest.in_trial and not guest.wild.practice_active and not arena.practice_suspended(member))
	assert(await _reach_table())
	assert(not guest.wild.request_practice(CITY, true))
	assert(not guest.in_trial and not guest.wild.practice_pending and not arena.practice_suspended(member))
	hunter.mark_combat()
	_press(KEY_F)
	assert(await _wait(func(): return denied.size() == 2, "Host did not refuse practice during combat"))
	assert(hunter.combat_left > 0.0 and not guest.in_trial and not arena.practice_suspended(member))
	hunter.combat_left = 0.0
	assert(await _wait(func(): return not guest.wild.practice_pending and not guest.wild.frame.actor.get("weapon_preparation_locked", true),
		"Practice did not unlock after combat"), "Canonical cooldown %s locked %s, guest cooldown %s locked %s, pending %s, point %s, foes %s" % [
			hunter.combat_left, arena._weapon_preparation_locked(hunter), guest.wild.frame.actor.get("combat_left"),
			guest.wild.frame.actor.get("weapon_preparation_locked"), guest.wild.practice_pending, hunter.position,
			arena.combat_enemies(member).filter(func(foe): return foe.patrol_engaged).map(
				func(foe): return [foe.station_camp, foe.position, foe.station_member])])
	guest.wild.practice_denied.disconnect(on_denied)
	return true

func _check_frozen_practice() -> bool:
	_press(KEY_E)
	_press(KEY_1)
	guest._cast_slot(5, guest.player.position)
	assert(await _wait(func(): return (hunter.ward_health > 0.0 and hunter.spells.guard_left > 0.0
		and not hunter.spells.field_snapshot().is_empty()), "Host did not accept initial support arts"))
	hunter.health = 137.5
	hunter.recovery_left = 4.7
	hunter.medicine_cooldown = 2.9
	hunter.jump_cooldown = 3.2
	var live_slots := guest.progress.slots.duplicate()
	var live_items := guest.progress.items.duplicate(true)
	var original_scope := hunter.ground_scope
	var keeper: WildArena.Hunter = arena.actors[1]
	keeper.cooldowns["spark"] = 3.0
	_press(KEY_F)
	assert(await _wait(func(): return _practicing() and arena.practice_suspended(member),
		"F near the city table did not acquire an authority practice hold"))
	assert(guest.coop.run_id == 0 and guest.outside_realm.distance_to(table_landing) < 0.08)
	assert(guest.wild.practice_active and not guest.wild.practice_pending)
	assert(guest.party.teleport_revision() == original_scope, "Local sandbox assigned a public world teleport revision")
	assert(arena.actors[member] == hunter and not hunter.in_world and host.party.practice_suspended(member))
	var frozen := _hunter_state(hunter)
	assert(frozen.health == 137.5 and frozen.ward > 0.0 and frozen.ward_left > 0.0 and frozen.guard.guard_left > 0.0)
	assert(not frozen.fields.is_empty() and float(frozen.medicine_cooldown) > 0.0 and float(frozen.jump_cooldown) > 0.0)
	assert(await _wait(func(): return not _remote_visible(host, member) and not _remote_visible(guest, 1),
		"Private and public avatars remained visible to each other"))
	assert(arena.snapshot(1, hunter.position).fields.all(func(field: Dictionary): return int(field.owner) != member))
	assert(guest.health == guest.practice.max_health() and guest.ward_health == 0.0 and guest.spells.guard_left == 0.0)
	var practice_slots := guest.practice.slots.duplicate()
	guest.practice.assign_skill(0, "spark")
	assert(guest.practice.slots[0] == "spark" and guest.practice.slots != practice_slots)
	guest.health = 23.0
	guest.qi = 6.0
	guest.recovery_left = 5.0
	await _frames(34)
	assert(_hunter_state(hunter) == frozen and arena.actors[member] == hunter, "Private practice advanced the server-owned fighter")
	assert(guest.wild.frame.is_empty(), "Public snapshots replaced the private practice frame")
	assert(keeper.health > 0.0 and keeper.in_world and float(keeper.cooldowns.get("spark", 0.0)) < 2.65 and not host.in_trial)
	assert(guest.health == 23.0 and guest.qi <= 13.0, "A public snapshot altered private vitals")
	_press(KEY_U)
	assert(guest.journal.active_page == "practice")
	var exit := guest.journal.find_child("PracticeExitButton", true, false) as Button
	assert(exit != null and not exit.disabled)
	exit.pressed.emit()
	assert(await _wait(func(): return (not guest.in_trial and guest.practice == null and hunter.in_world
		and hunter.ground_scope > original_scope and _remote_visible(host, member)), "Guest did not leave through the practice panel"))
	assert(arena.actors[member] == hunter and not host.party.practice_suspended(member))
	assert(guest.party.teleport_revision() == original_scope + 1 and hunter.ground_scope == original_scope + 1)
	assert(not guest.wild.practice_active and not guest.wild.practice_pending)
	assert(guest.wild.frame.actor.combat_pose_scope == original_scope + 1)
	assert(_flat(hunter.position).distance_to(_flat(frozen.point)) < 0.05 and guest._location().distance_to(_flat(frozen.point)) < 0.08)
	assert(absf(angle_difference(guest.yaw, TABLE_YAW)) < 0.08)
	assert(guest.progress.slots == live_slots and guest.progress.items == live_items)
	assert(guest.health == hunter.health and absf(guest.health - float(frozen.health)) < 0.05)
	assert(guest.ward_health == float(frozen.ward) and guest.ward_left > 0.0)
	assert(_resumed_timers_match(frozen))
	return true

func _resumed_timers_match(frozen: Dictionary) -> bool:
	assert(hunter.medicine_cooldown <= float(frozen.medicine_cooldown) and hunter.medicine_cooldown > 2.0)
	assert(hunter.jump_cooldown <= float(frozen.jump_cooldown) and hunter.jump_cooldown > 2.2)
	assert(hunter.spells.guard_left <= float(frozen.guard.guard_left) and hunter.spells.guard_left > 0.75)
	assert(not hunter.spells.field_snapshot().is_empty())
	return absf(guest.qi - hunter.qi) < 2.0

func _check_cancel_and_disconnect() -> bool:
	var former_scope := hunter.ground_scope
	_press(KEY_F)
	assert(guest.wild.practice_pending and not guest.in_trial)
	_press(KEY_M)
	assert(guest.journal.active_page == "map")
	guest.journal.travel_requested.emit("home")
	var site: Dictionary = Data.site("home")
	var destination := Vector2(site.point) + Vector2.DOWN * (2.1 if site.has("actor") else 1.8)
	assert(await _wait(func(): return (not guest.wild.practice_active and not guest.wild.practice_pending
		and not guest.in_trial and hunter.in_world and not arena.practice_suspended(member)
		and guest._location().distance_to(destination) < 0.13 and _flat(hunter.position).distance_to(destination) < 0.13),
		"Map travel wedged behind a pending practice request"))
	assert(hunter.ground_scope > former_scope and guest.ward_health == 0.0 and guest.spells.guard_left == 0.0)
	assert(await _reach_table())
	_press(KEY_F)
	assert(await _wait(func(): return _practicing() and arena.practice_suspended(member),
		"The same table could not be entered again after release"))
	var frozen_health := hunter.health
	host.party.leave_game()
	assert(await _wait(func(): return guest.party.mode == "offline" and not guest.in_trial and guest.practice == null,
		"Guest stayed in private practice after room closure"))
	assert(guest._location().distance_to(PREJOIN) < 0.08 and absf(angle_difference(guest.yaw, PREJOIN_YAW)) < 0.08)
	assert(guest.party.remotes.is_empty() and not guest.wild.attached and not guest.wild.practice_active and not guest.wild.practice_pending)
	assert(absf(guest.health - frozen_health) < 0.05 and guest.ward_health == 0.0 and guest.spells.guard_left == 0.0)
	return true

func _check_host_practice() -> bool:
	var facing := -0.67
	var landing := Data.Regions.PINE_MASTER_POINT + Vector2(0.0, 0.91)
	host._ground_teleport(landing, facing)
	assert(await _wait(func(): return "联系顾燧" in host._prompt() and host.player.is_on_floor(),
		"The room owner's fighter did not settle at the transmission"))
	assert(host.progress.pine_results == 0 and host.landscape.pine_master_is_projection())
	var port := _port()
	assert(host.party.host_game(port) == OK and guest.party.join_game("127.0.0.1:%d" % port) == OK)
	assert(await _wait(func(): return (guest.party.mode == "guest" and host.wild._arena != null
		and host.wild._arena.actors.has(1) and _remote_visible(guest, 1)), "Host did not appear in the second room"))
	var room: WildArena = host.wild._arena
	var body: WildArena.Hunter = room.actors[1]
	body.health = 129.5
	body.recovery_left = 5.0
	guest.set_process_input(false)
	host.set_process_input(true)
	_press(KEY_F)
	host.set_process_input(false)
	guest.set_process_input(true)
	assert(host.journal.active_page == "dialogue" and host.journal.page_title.text == "顾燧 · 传讯")
	var training: Button
	for action: Button in host.journal.page_content.find_children("*", "Button", true, false):
		if action.text == "带替命符演练":
			training = action
			break
	assert(training != null)
	training.pressed.emit()
	assert(await _wait(func(): return (host.practice != null and host.fire_drill and host.pine_ward and room.practice_suspended(1)
		and not _remote_visible(guest, 1)), "The room owner could not train through the transmission"))
	assert(body.health == 129.5)
	assert(not guest.in_trial and guest.wild.attached and host.wild.practice_active)
	host.health = 12.0
	host.party.leave_game()
	assert(await _wait(func(): return (host.party.mode == "offline" and host.practice == null and not host.in_trial
		and guest.party.mode == "offline"), "Host closing a room remained in practice"))
	assert(host._location().distance_to(landing) < 0.08 and absf(angle_difference(host.yaw, facing)) < 0.08)
	assert(absf(host.health - 129.5) < 0.05 and host.ward_health == 0.0 and host.spells.guard_left == 0.0)
	assert(host.progress.pine_results == 0 and not host.pine_ward and host.landscape.pine_master_is_projection())
	assert(not host.wild.practice_active and not host.wild.practice_pending and host.party.remotes.is_empty())
	return guest._location().distance_to(PREJOIN) < 0.08

func _reach_table() -> bool:
	guest._ground_teleport(table_landing, TABLE_YAW)
	assert(await _wait(func(): return (_flat(hunter.position).distance_to(table_landing) < 0.08
		and guest.player.is_on_floor()), "Host did not accept the city-table destination"))
	return guest._city_practice_origin() == CITY and "试法台" in guest._prompt()

func _hunter_state(actor: WildArena.Hunter) -> Dictionary:
	return {"point": actor.position, "facing": actor.facing, "health": actor.health, "qi": actor.qi,
		"cooldowns": actor.cooldowns.duplicate(), "basic_cooldown": actor.basic_cooldown,
		"medicine_cooldown": actor.medicine_cooldown, "jump_cooldown": actor.jump_cooldown,
		"recovery": actor.recovery_left, "guard": actor.spells.protection_state(),
		"ward": actor.ward_health, "ward_left": actor.ward_left, "fields": actor.spells.field_snapshot()}

func _practicing() -> bool:
	return guest.in_trial and guest.practice_city == CITY and guest.active_realm == "practice" and guest.practice != null

func _remote_visible(game: Session, id: int) -> bool:
	var view := game.party.remotes.get(id) as Node3D
	return is_instance_valid(view) and view.is_visible_in_tree()

func _mount(title: String, background := false) -> Session:
	var game := Session.new()
	game.profile_path = ""
	game.character_data = Profile.validate({"name": title})
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(game)
	assert(game.progress.path.is_empty() and game.settings.settings_path.is_empty())
	assert(game.progress.learn("guard") and game.progress.learn("springwell"))
	assert(game.progress.assign("guard", 3) and game.progress.assign("springwell", 5))
	if background:
		game.hide()
		game.set_process_input(false)
	return game

func _press(key: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = down
		root.push_input(event)

static func _flat(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)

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
