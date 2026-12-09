extends SceneTree

const Data := preload("res://games/cultivation/cultivation_data.gd")
const Enemy := preload("res://games/cultivation/cultivation_enemy.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Session := preload("res://games/cultivation/cultivation_session.gd")
const Wild := preload("res://games/cultivation/cultivation_wild_arena.gd")
const CAMP_ID := "station_camp_01"
const MEMBER := 0
const WAKE := 3.312
const LEASH := 8.64
const REACH := 1.584
const WINDUP := 0.55
const RECOVERY := 1.75
const DAMAGE := 14
const STEP := 0.05

func _initialize() -> void:
	create_timer(46.0, true, false, true).timeout.connect(func():
		push_error("Cultivation patrol combat checks did not complete")
		quit(1)
	)
	call_deferred("_check")

func _check() -> void:
	var game := _mount("驿路试客")
	game.set_physics_process(false)
	var camp: Vector2 = Data.Stations.CAMPS[CAMP_ID].point
	game._ground_teleport(camp + Vector2(0.0, 3.6), 0.0)
	await physics_frame
	await physics_frame
	assert(game.progress.station_book.bounty_camp.is_empty())
	var foe := _member(game.station_patrols.enemies)
	assert(foe != null and foe.station_beast != null and not foe.is_queued_for_deletion())
	assert(_check_wake(game, foe))
	assert(_check_attacks(game, foe))
	assert(_check_return_and_recovery(game, foe))
	assert(_check_streaming_memory(game, foe, camp))
	assert(game.progress.station_book.bounty_camp.is_empty() and game.progress.station_book.foes_defeated == 0)
	game.queue_free()
	await game.tree_exited
	assert(await _check_room(camp))
	print("MORPH_CULTIVATION_PATROL_COMBAT_OK")
	quit()

func _check_wake(game: Session, foe: Enemy) -> bool:
	var home: Vector2 = _flat(foe.position)
	var start := foe.position
	_stand(game, home + Vector2.RIGHT * (WAKE + 0.14))
	foe.tick(STEP, game.player.position)
	assert(not foe.patrol_engaged and foe.windup == 0.0 and foe.position.distance_to(start) < 0.1)
	foe.position = start
	_stand(game, home + Vector2.RIGHT * (WAKE - 0.14))
	var gap := _flat(foe.position).distance_to(game._location())
	foe.tick(0.12, game.player.position)
	assert(foe.patrol_engaged and foe.windup == 0.0)
	assert(_flat(foe.position).distance_to(game._location()) < gap - 0.04, "An awakened patrol did not pursue")
	assert(not Data.WeaponArts.is_submerged(foe.position))
	return true

func _check_attacks(game: Session, foe: Enemy) -> bool:
	var anchor := _flat(foe._patrol_home)
	var cases := [
		{"offset": Vector2.RIGHT * 1.42, "damage": DAMAGE},
		{"offset": Vector2.UP * 0.95, "damage": 0},
		{"offset": Vector2.LEFT * 0.95, "damage": 0},
		{"offset": Vector2.RIGHT * (REACH + 0.10), "damage": 0},
		{"offset": Vector2(0.42, sqrt(1.0 - 0.42 * 0.42)) * 1.4, "damage": DAMAGE},
		{"offset": Vector2(0.34, sqrt(1.0 - 0.34 * 0.34)) * 1.4, "damage": 0},
	]
	for index in cases.size():
		foe.position = _ground(game, anchor)
		foe.recovery = 0.0
		_stand(game, anchor + Vector2.RIGHT * 0.94)
		game.health = game.progress.max_health()
		var before := game.health
		foe.tick(STEP, game.player.position)
		assert(is_equal_approx(foe.windup, WINDUP) and foe._active_hazards.size() == 1)
		var locked := foe._active_hazards.duplicate(true)
		assert(_check_cone(locked[0], Vector2.RIGHT))
		var hazard := foe._hazard_marker
		assert(hazard != null and hazard.visible and hazard.mesh.get_surface_count() > 0)
		if index == 0:
			assert(_check_floor_projection(game, hazard, locked[0]))
		_stand(game, anchor + cases[index].offset)
		foe.tick(WINDUP - 0.02, game.player.position)
		assert(game.health == before and foe._active_hazards == locked and foe.windup > 0.0)
		foe.tick(0.03, game.player.position)
		var expected: int = cases[index].damage
		assert(game.health == before - expected, "Patrol hit did not match visible cone for placement %d" % index)
		assert(is_equal_approx(foe.recovery, RECOVERY) and foe.windup == 0.0)
		foe.tick(0.25, game.player.position)
		assert(game.health == before - expected and foe.windup == 0.0)
	return true

func _check_return_and_recovery(game: Session, foe: Enemy) -> bool:
	var home := _flat(foe._patrol_home)
	var key := foe.get_instance_id()
	foe.position = _ground(game, home + Vector2.RIGHT * 2.46)
	foe.recovery = 0.0
	game._hit(foe, 15)
	var wounded := foe.health
	_stand(game, home + Vector2.RIGHT * (LEASH - 0.14))
	foe.tick(STEP, game.player.position)
	assert(foe.patrol_engaged and foe.health == wounded, "Patrol disengaged before reaching its home leash")
	_stand(game, home + Vector2.RIGHT * (LEASH + 0.14))
	var gap := _flat(foe.position).distance_to(home)
	foe.tick(0.12, game.player.position)
	assert(not foe.patrol_engaged and _flat(foe.position).distance_to(home) < gap and foe.health == wounded)
	for step in 35:
		foe.tick(STEP, game.player.position)
		if _flat(foe.position).distance_to(home) < 0.98:
			break
	assert(_flat(foe.position).distance_to(home) < 1.17 and foe.get_instance_id() == key)
	var at_home := foe.health
	for step in 20:
		foe.tick(STEP, game.player.position)
	assert(foe.health == at_home + 2, "Idle recovery was not two HP per second")
	var remaining := foe.health
	_stand(game, _flat(foe.position) + Vector2.RIGHT * (WAKE - 0.35))
	foe.tick(0.12, game.player.position)
	assert(foe.patrol_engaged and foe.health == remaining and foe.get_instance_id() == key)
	assert(foe.health < int(Data.Stations.CAMPS[CAMP_ID].enemies[MEMBER].health))
	return true

func _check_cone(zone: Dictionary, aim: Vector2) -> bool:
	assert(zone.shape == "cone" and is_equal_approx(float(zone.radius), REACH))
	assert(is_equal_approx(cos(float(zone.arc)), 0.38))
	return Vector2(sin(float(zone.angle)), cos(float(zone.angle))).dot(aim) > 0.985

func _check_streaming_memory(game: Session, foe: Enemy, camp: Vector2) -> bool:
	var wounded := foe.health
	var original := foe.get_instance_id()
	game._ground_teleport(camp + Vector2.DOWN * 33.0, 0.0)
	assert(_member(game.station_patrols.enemies) == null and foe.is_queued_for_deletion())
	game._ground_teleport(camp + Vector2.DOWN * 3.6, 0.0)
	var returned := _member(game.station_patrols.enemies)
	assert(returned != null and returned.get_instance_id() != original and returned.health == wounded)
	return not returned.patrol_engaged and returned.windup == 0.0 and returned._active_hazards.is_empty()

func _check_floor_projection(game: Session, marker: MeshInstance3D, zone: Dictionary) -> bool:
	var vertices: PackedVector3Array = marker.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	assert(vertices.size() >= 30)
	var minimum := INF
	var maximum := -INF
	for local: Vector3 in vertices:
		var point := marker.global_transform * local
		var floor := _ground(game, _flat(point))
		assert(absf(point.y - floor.y) < 0.29 and point.y > floor.y - 0.10, "Warning detached from the terrain")
		assert(_flat(point).distance_to(_flat(zone.origin)) <= REACH + 0.08)
		minimum = minf(minimum, point.y)
		maximum = maxf(maximum, point.y)
	return maximum - minimum > 0.025

func _check_room(camp: Vector2) -> bool:
	var guest := _mount("联机驿路访客")
	var host := _mount("联机驿路房主", true)
	host._ground_teleport(camp + Vector2(2.0, 3.9), 0.0)
	await physics_frame
	var port := _port()
	assert(host.party.host_game(port) == OK and guest.party.join_game("127.0.0.1:%d" % port) == OK)
	assert(await _wait(func(): return guest.party.mode == "guest" and not guest.wild.frame.get("actor", {}).is_empty(),
		"Guest did not register for Wild combat"))
	var id := guest.party.multiplayer.get_unique_id()
	var arena: Wild = host.wild._arena
	assert(await _wait(func(): return arena.actors.has(id) and not _row(guest).is_empty(), "Host did not stream the camp"))
	var patrol := _authority_foe(arena)
	assert(patrol != null)
	for entry in arena._loaded.values():
		if is_instance_valid(entry.foe):
			entry.foe.interrupt_attack()
			entry.foe.recovery = 60.0
	var hunter: Wild.Hunter = arena.actors[id]
	var keeper: Wild.Hunter = arena.actors[1]
	var aim := _flat(hunter.position).direction_to(_flat(keeper.position))
	assert(not aim.is_zero_approx())
	var origin := _flat(hunter.position) - aim * 0.95
	patrol.position = _ground(host, origin)
	patrol.recovery = 0.0
	var before := hunter.health
	var host_before := keeper.health
	assert(await _wait(func(): return _visible_warning(guest) and _visible_warning(host),
		"The authoritative patrol warning did not reach both 3D views"))
	var row := _row(guest)
	assert(row.target == id and row.hazards.size() == 1 and _check_cone(row.hazards[0], aim))
	assert(_row(host).hazards == row.hazards)
	assert(_member(guest.station_patrols.shared_enemies)._active_hazards == row.hazards)
	var resolved := await _wait(func(): return hunter.health == before - DAMAGE and guest.health == before - DAMAGE,
		"Authoritative warning did not resolve to one 14-point hit")
	assert(resolved, "Authoritative warning did not resolve to one 14-point hit")
	assert(keeper.health == host_before and host.health == host_before)
	assert(await _wait(func(): return _damage_marks(guest) == 1 and _damage_marks(host) == 1,
		"Patrol hit was not represented identically in both viewers"))
	for frame in 12:
		await physics_frame
	assert(hunter.health == before - DAMAGE and _damage_marks(guest) == 1 and _damage_marks(host) == 1,
		"Repeated snapshots applied or displayed the same hit twice")
	host.party.leave_game()
	assert(await _wait(func(): return guest.party.mode == "offline", "Room did not close"))
	host.queue_free()
	guest.queue_free()
	await process_frame
	await process_frame
	return true

func _authority_foe(arena: Wild) -> Enemy:
	for entry in arena._loaded.values():
		var foe: Enemy = entry.foe
		if is_instance_valid(foe) and foe.station_camp == CAMP_ID and foe.station_member == MEMBER:
			return foe
	return null

func _row(game: Session) -> Dictionary:
	for row: Dictionary in game.wild.frame.get("enemies", []):
		if row.camp == CAMP_ID and int(row.member) == MEMBER:
			return row
	return {}

func _visible_warning(game: Session) -> bool:
	var row := _row(game)
	var replica := _member(game.station_patrols.shared_enemies)
	return (not row.get("hazards", []).is_empty() and is_instance_valid(replica)
		and is_instance_valid(replica._hazard_marker) and replica._hazard_marker.visible)

func _damage_marks(game: Session) -> int:
	return game.combat_feedback.find_children("Feedback_player_damage_*", "Node3D", false, false).filter(
		func(mark: Node): return not mark.is_queued_for_deletion() and int(mark.get_meta("amount", 0)) == DAMAGE).size()

func _mount(title: String, background := false) -> Session:
	var game := Session.new()
	game.profile_path = ""
	game.character_data = Profile.validate({"name": title})
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(game)
	assert(game.progress.path.is_empty() and game.settings.settings_path.is_empty())
	if background:
		game.hide()
		game.set_process_input(false)
	return game

func _member(foes: Array[Enemy]) -> Enemy:
	for foe in foes:
		if is_instance_valid(foe) and foe.station_camp == CAMP_ID and foe.station_member == MEMBER:
			return foe
	return null

func _stand(game: Session, point: Vector2) -> void:
	game.player.position = _ground(game, point) + Vector3.UP * 0.15
	game.player.velocity = Vector3.ZERO

func _ground(game: Session, point: Vector2) -> Vector3:
	return Vector3(point.x, game.landscape.road_height_at(point.x, point.y), point.y)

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
