extends SceneTree

const Game := preload("res://games/princess/princess_session.gd")
const Inventory := Game.Inventory
var game: Game
var folder := ""
var role := ""
var port := 31062
var endpoint := ""
var profile := ""
var point := Vector2.ZERO
var _keys := {}

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	assert(args.size() == 4)
	role = args[0]
	folder = args[1]
	endpoint = args[2]
	port = int(args[3])
	profile = folder.path_join(role + ".json")
	create_timer(150.0).timeout.connect(func(): quit(1))
	run.call_deferred()

func run() -> void:
	await _spawn_game()
	while game.is_loading() or game.room==null: await process_frame
	if role == "host":
		await host_flow()
	elif role == "builder":
		await guest_flow()
	else:
		await second_guest()
	print("SPACE_LAN_OK ", role)
	quit()

func _spawn_game() -> void:
	var bag := Inventory.new(profile)
	if not bag.preference(Game.Estate.Clock.SAVE_KEY, null):
		var initial := 23.0 if role == "host" else 11.0
		var epoch := Time.get_unix_time_from_system() - fposmod(initial - Game.Estate.Clock.FIRST_HOUR, 24.0) * Game.Estate.Clock.DAY_SECONDS / 24.0
		assert(bag.set_preference(Game.Estate.Clock.SAVE_KEY, epoch))
	game = preload("res://games/princess/game.tscn").instantiate() as Game
	game.profile_path = profile
	game.character_data = Game.Profile.defaults()
	game.character_data.name = role
	root.add_child(game)
	if not game.initial_content_built:
		await game.initial_content_ready

func clock_matches(epoch: float) -> bool:
	var expected := Game.Estate.Clock.FIRST_HOUR + (Time.get_unix_time_from_system() - epoch) * 24.0 / Game.Estate.Clock.DAY_SECONDS
	return absf(wrapf(game.estate.clock.hours() - expected, -12.0, 12.0)) < .035

func _mark(key: String, value := "ok") -> void:
	var file := FileAccess.open(folder.path_join(key), FileAccess.WRITE)
	assert(file != null)
	file.store_string(value)
	file.close()

func _read(key: String) -> String:
	return FileAccess.get_file_as_string(folder.path_join(key)) if FileAccess.file_exists(folder.path_join(key)) else ""

func wait_until(predicate: Callable, label: String, limit_ms := 14000) -> void:
	var deadline := Time.get_ticks_msec() + limit_ms
	while not predicate.call() and Time.get_ticks_msec() < deadline:
		await create_timer(.045).timeout
	if not predicate.call():
		push_error("Timed out: " + label)
		quit(1)

func wait_marker(key: String) -> void:
	await wait_until(func(): return not _read(key).is_empty(), key)

func valid_point(offset: Vector2) -> Vector2:
	var pick := Vector2.ZERO
	for x in range(43,58):
		for z in range(31,48):
			var next := Vector2(x, z) + offset
			if game.construction.error_at(Inventory.LAMP, next).is_empty():
				pick = next
				break
		if pick != Vector2.ZERO: break
	assert(pick != Vector2.ZERO)
	return pick

func host_flow() -> void:
	assert(game.inventory.award_once("fixture", {Inventory.LAMP: 1}))
	point = valid_point(Vector2.ZERO)
	assert(game.construction.edit("place", game.inventory.player_id(), Inventory.make_id(), Inventory.LAMP, point, 0, true).is_empty())
	var placement: String = game.construction.rows.keys()[0]
	assert(game.room.host(port).is_empty())
	_mark("host_epoch", str(game.inventory.preference(Game.Estate.Clock.SAVE_KEY, 0.0)))
	_mark("host_open",game.room.address)
	await wait_marker("clock_drift")
	game.room._clock_sync_left = 0.0
	await wait_marker("guest_ready")
	var guest := _read("guest_ready")
	game.room.authorize(guest, true)
	await wait_marker("upstairs_furniture")
	var upstairs_id:=_read("upstairs_furniture")
	await wait_until(func():
		var actor: Array=game.room.positions.get(guest,[])
		return actor.size()>4 and actor[4] and game.estate.on_upper_floor(actor[0]) and game._visitors.has(guest) and game._visitors[guest].motion.low_stance, "房主看到访客在二楼蹲下")
	assert(game.construction.rows[upstairs_id].get("upper",false))
	assert(game.construction.models[upstairs_id].global_position.y>game.estate.castle_height+4)
	assert(not game.room._edit_in_reach(guest,"remove",placement,point))
	_mark("host_saw_upstairs")
	await wait_marker("builder_tiger")
	var crag_approach:=Game.Estate.Geo.WHITE_CRAG+Vector2(23,4)
	await wait_until(func():
		var actor: Array=game.room.positions.get(guest,[])
		return actor.size()>2 and Vector2(actor[0].x,actor[0].z).distance_to(crag_approach)<5.0,
		"房主收到访客抵达白石崖的位置")
	var tiger_id:=game.activities.herds.TIGER_ID
	var tiger:=game.activities.animal(tiger_id)
	assert(tiger and tiger.level==18 and game.player.position.distance_to(tiger.position)>900)
	await wait_until(func():
		var gear:=game._visitors[guest].skeleton.get_node_or_null("RoyalWeaponGrip") as BoneAttachment3D
		return gear and gear.get_meta("item_id")=="bow" and gear.bone_name=="J_Bip_C_Chest","访客的弓箭收在背上")
	_mark("host_saw_crag")
	await wait_until(func(): return tiger.health<tiger.maximum and tiger.participants.has(guest),"房主结算远端访客的白虎命中")
	_mark("host_crag_hit",str(tiger.health))
	await wait_marker("shared_mark")
	await wait_until(func(): return game.activities.marks.active.has(guest) and game.hud.chart.party_marks.has(guest),"房主收到访客舆图集合点")
	assert(game.hud.marks_readout.text.contains("builder") and game.hud.marks_readout.text.contains("米"))
	await wait_marker("moved")
	var moved := Vector2(point.x + 1.0, point.y)
	assert(game.construction.position_of(game.construction.rows[placement]).is_equal_approx(moved))
	await wait_marker("guest_placed")
	var placed := _read("guest_placed")
	assert(game.construction.rows[placed].owner == guest)
	await wait_marker("second_site")
	var coordinates := _read("second_site").split(",")
	var expected := Vector2(float(coordinates[0]), float(coordinates[1]))
	await wait_until(func():
		if not game.room.positions.has(guest): return false
		var here: Vector3 = game.room.positions[guest][0]
		return Vector2(here.x, here.z).distance_to(expected) <= 1.5, "updated guest position within collision-adjusted tolerance")
	_mark("second_ready")
	await wait_marker("lost_ack_id")
	var lost := Game.Construction.placement_id(guest, _read("lost_ack_id"))
	await wait_until(func(): return game.construction.rows.has(lost), "host committed placement before guest received ACK")
	_mark("host_committed")
	await wait_marker("guest_rejoined")
	assert(game.construction.rows.size() == 3 and game.construction.rows.has(lost))
	game._walk_to(game.estate.ground(Game.Estate.HUNT_SITE) + Vector3.UP * .04)
	game.activities.request(game, "hunt_begin")
	await wait_marker("guest_saw_hunt")
	await clear_pack()
	await wait_marker("guest_saw_clear")
	game._walk_to(game.estate.ground(Game.Estate.RANGE_SITE) + Vector3.UP * .04)
	game.activities.request(game, "range_begin")
	for board in game.estate.targets:
		game._hit({"position": board.global_position, "collider": board}, 20)
	await wait_marker("guest_saw_range")
	game._walk_to(game.activities.kart.position)
	game.activities.enter_car(game)
	game._walk_to(game.estate.ground(Game.Estate.RACE_SITE)+Vector3.UP*.07)
	game.activities.request(game,"race_begin")
	for gate: int in Game.Activities.GATES:
		game.player.global_position = game.estate.ground(Game.Estate.RACE_POINTS[gate]) + Vector3.UP * .07
		await physics_frame
		await physics_frame
	await wait_marker("guest_saw_race")
	game.activities.leave_car(game)
	game.room.authorize(guest, false)
	_mark("revoked")
	await wait_until(func(): return game.activities.hunt_active, "guest started a hunt after revocation")
	_mark("host_saw_guest_hunt")
	await wait_until(func(): return game.activities.hunt_started and not game.activities.hunt_active and game.activities.hunt_left == 0,
		"guest finished the hunt on the host")
	await wait_until(func(): return int(game.activities.range_marks.get(guest, 0)) == 7, "host received the guest's target round")
	await wait_until(func(): return int(game.activities.races.get(guest, {}).get("time", 0)) > 0, "host timed a lap driven by the guest", 32000)
	_mark("host_saw_guest_lap", str(game.activities.races[guest].time))
	await host_outings(guest)
	game.room.authorize(guest,true)
	_mark("gallery_open")
	await wait_marker("gallery_posted")
	await wait_marker("viewed_plaque")
	game.room.authorize(guest,false)
	await boss_host(guest)
	await wait_marker("guest_offline")
	await wait_until(func(): return not game.room.members.has(guest), "guest disconnected")
	if not _read("helper_ready").is_empty():
		game.room.authorize(_read("helper_ready"), true)
	else:
		await wait_marker("helper_ready")
		game.room.authorize(_read("helper_ready"), true)
	await wait_marker("helper_removed")
	assert(game.inventory.data.refunds.has(placed))
	game.room.leave()
	game.free()
	await _spawn_game()
	while game.is_loading() or game.room==null: await process_frame
	assert(game.inventory.data.refunds.has(placed))
	assert(game.room.host(port).is_empty())
	_mark("reopened", placed)
	await wait_marker("guest_refund")
	await wait_until(func(): return not game.inventory.data.refunds.has(placed), "receipt confirmed")
	_mark("done")
	await create_timer(.30).timeout

func guest_flow() -> void:
	await wait_marker("host_open")
	assert(game.inventory.award_once("fixture", {Inventory.LAMP: 2, Inventory.DESK: 1}))
	assert(game.room.join(endpoint).is_empty())
	await wait_until(func(): return game.room.mode == Game.Room.Mode.GUEST and game.construction.rows.size() == 1, "initial buildings")
	var own_epoch: float = game.inventory.preference(Game.Estate.Clock.SAVE_KEY, 0.0)
	assert(clock_matches(float(_read("host_epoch"))))
	assert(game.estate.lighting.lamp_strength > .95 and not clock_matches(own_epoch))
	game.estate.clock.follow_host(14.0)
	_mark("clock_drift")
	await wait_until(func(): return clock_matches(float(_read("host_epoch"))), "房主校准访客的庄园时间")
	var stable_id := game.inventory.player_id()
	var placement: String = game.construction.rows.keys()[0]
	var original := game.construction.position_of(game.construction.rows[placement])
	game._walk_to(game.estate.ground(original + Vector2(2, 1)) + Vector3.UP * .05)
	_mark("guest_ready", stable_id)
	await wait_until(func(): return game.room.can_build(), "host grant")
	var upstairs_point:=Game.Estate.CASTLE_SITE-Vector2(-3.1,-1.45)
	var desks:=game.inventory.count(Inventory.DESK)
	game._walk_to(game.estate.furnishing_base(upstairs_point+Vector2(-1.5,1),true)+Vector3.UP*.05)
	assert(game._set_crouched(true))
	await create_timer(.4).timeout
	game.room.submit("place",Inventory.DESK,upstairs_point,0,{"upper":true,"undoable":true})
	await wait_until(func(): return game.inventory.data.outbox.is_empty() and game.construction.nearest(upstairs_point,.4,true)!="","访客在二楼摆放书桌")
	_mark("upstairs_furniture",game.construction.nearest(upstairs_point,.4,true))
	await wait_marker("host_saw_upstairs")
	game.room.submit("undo","",upstairs_point,0)
	await wait_until(func(): return game.inventory.data.outbox.is_empty() and game.construction.rows.size()==1 and game.inventory.count(Inventory.DESK)==desks,"二楼家具撤销返还访客")
	assert(game._set_crouched(false))
	var crag_approach:=Game.Estate.Geo.WHITE_CRAG+Vector2(23,4)
	game._walk_to(game.estate.ground(crag_approach)+Vector3.UP*.07)
	await create_timer(.3).timeout
	await wait_until(func():
		var actor: Array=game.room.positions.get(stable_id,[])
		return actor.size()>2 and Vector2(actor[0].x,actor[0].z).distance_to(crag_approach)<5.0,
		"白虎试射前等待位置同步")
	game._equip(Game.Weapon.BOW)
	game._set_holstered(true)
	var tiger_id:=game.activities.herds.TIGER_ID
	await wait_until(func(): return is_instance_valid(game.activities.animal(tiger_id)),"访客独自在白石崖找到常驻白虎")
	var tiger:=game.activities.animal(tiger_id)
	assert(tiger.level==18)
	_mark("builder_tiger")
	await wait_marker("host_saw_crag")
	game._set_holstered(false)
	game.combat.active_skill=Game.Skill.NORMAL
	game._hit({"position":tiger.position,"collider":tiger},24)
	await wait_marker("host_crag_hit")
	await wait_until(func(): return tiger.health==int(_read("host_crag_hit")),"白虎血量在两端一致")
	game._equip(Game.Weapon.BOW)
	var move_approach:=original+Vector2(2,1)
	game._walk_to(game.estate.ground(move_approach)+Vector3.UP*.05)
	await create_timer(.4).timeout
	await wait_until(func():
		var state: Array=game.room.positions.get(stable_id,[])
		return state.size()>2 and int(state[2])==0 and Vector2(state[0].x,state[0].z).distance_to(move_approach)<1.0,
		"房主收到好友的最新位置后再测试移动权限")
	var moved := original + Vector2(1, 0)
	game._show("map")
	game.hud._waypoints[0]=original
	game.hud.mark_requested.emit()
	game._show("")
	await wait_until(func(): return game.activities.marks.active.has(stable_id),"访客收到自己通过舆图发送的标记")
	_mark("shared_mark")
	game.room.submit("move",placement,moved,.8,{"undoable":true})
	await wait_until(func(): return game.inventory.data.outbox.is_empty() and game.construction.position_of(game.construction.rows[placement])==moved,"好友试摆房主家具")
	game.room.submit("undo","",original,0)
	await wait_until(func(): return game.inventory.data.outbox.is_empty() and game.construction.position_of(game.construction.rows[placement])==original,"访客撤销移动")
	game.room.submit("move", placement, moved, .8)
	await wait_until(func(): return game.construction.position_of(game.construction.rows[placement]).is_equal_approx(moved), "guest moved host object")
	_mark("moved")
	point = valid_point(Vector2(2, 3))
	game._walk_to(game.estate.ground(point + Vector2(2, 1)) + Vector3.UP * .05)
	await create_timer(.4).timeout
	game.room.submit("place", Inventory.LAMP, point, 0)
	await wait_until(func(): return game.inventory.data.outbox.is_empty() and game.construction.rows.size() == 2, "guest placement acknowledged")
	var placed := ""
	for id: String in game.construction.rows:
		if game.construction.rows[id].owner == stable_id:
			placed = id
	assert(not placed.is_empty() and game.inventory.count(Inventory.LAMP) == 1)
	_mark("guest_placed", placed)
	point = valid_point(Vector2.ZERO)
	# The test needs a fixed build position while deliberately stopping ENet polling.
	game.set_physics_process(false)
	var approach := point + Vector2(2, 1)
	game._walk_to(game.estate.ground(approach) + Vector3.UP * .05)
	_mark("second_site", "%s,%s" % [approach.x, approach.y])
	for i in 16:
		game.room.update_presence(game.player.global_position, 0.0, 0)
		await create_timer(.04).timeout
	await wait_marker("second_ready")
	multiplayer_poll = false
	game.room.submit("place", Inventory.LAMP, point, 0)
	assert(game.inventory.data.outbox.size() == 1)
	_mark("lost_ack_id", game.inventory.data.outbox.keys()[0])
	await wait_marker("host_committed")
	game.room.leave()
	assert(clock_matches(own_epoch) and game.inventory.preference(Game.Estate.Clock.SAVE_KEY, 0) == own_epoch)
	multiplayer_poll = true
	game.set_physics_process(true)
	assert(game.inventory.count(Inventory.LAMP) == 0 and game.inventory.data.outbox.size() == 1)
	await create_timer(.35).timeout
	assert(game.room.join(endpoint).is_empty())
	await wait_until(func(): return game.room.mode == Game.Room.Mode.GUEST and game.inventory.data.outbox.is_empty(), "replayed result after missing ACK")
	assert(game.construction.rows.size() == 3 and game.inventory.count(Inventory.LAMP) == 0)
	assert(clock_matches(float(_read("host_epoch"))))
	_mark("guest_rejoined")
	await wait_until(func(): return game.activities.hunt_active and game.activities.hunt_left == 2, "hunt start replicated")
	_mark("guest_saw_hunt")
	await wait_until(func(): return game.activities.hunt_started and not game.activities.hunt_active and game.activities.hunt_left == 0, "hunt result replicated")
	_mark("guest_saw_clear")
	await wait_until(func(): return game.activities.range_marks.get(game.room.host_id, 0) == 7, "range result replicated")
	_mark("guest_saw_range")
	await wait_until(func(): return int(game.activities.races.get(game.room.host_id, {}).get("time", 0)) > 0, "race result replicated")
	_mark("guest_saw_race")
	await wait_marker("revoked")
	await wait_until(func(): return not game.room.can_build(), "permission revoked")
	game.room.submit("remove", placement, moved, 0)
	assert(game.inventory.data.outbox.is_empty() and game.construction.rows.has(placement))
	await guest_activities(stable_id)
	await guest_outings(stable_id)
	await wait_marker("gallery_open")
	await wait_until(func(): return game.room.can_build(),"收藏馆共建授权")
	game._walk_to(game.estate.ground(Game.Estate.STAND+Vector2(0,1.5)))
	game._update_location()
	await create_timer(.40).timeout
	game._interact()
	assert(game._page=="gallery" and game.gallery.save_button)
	var earned: Dictionary=game.inventory.pieces(Inventory.TROPHY)[0]
	game.gallery.title.text="好友一起留下的鹿角"
	game.gallery.turn.value=45
	game.gallery.save_button.pressed.emit()
	await wait_until(func(): return game.inventory.data.outbox.is_empty() and not game.construction.nearest(Game.Estate.STAND,.65).is_empty(),"当场陈列新获得的鹿角")
	_mark("gallery_posted",earned.id)
	game._show("")
	await wait_marker("boss_open")
	await wait_until(func(): return not game.outings.runes.state.is_empty(),"客端收到岩盾")
	var rune:=game.outings.runes
	game._walk_to(game.estate.ground(rune.point(rune.state.points[0]))+Vector3.UP*.08)
	await create_timer(.38).timeout
	assert(game._near()=="rune")
	game._interact()
	await wait_marker("boss_tagged")
	game.room.leave()
	_mark("guest_offline")
	await wait_marker("reopened")
	assert(game.room.join(endpoint).is_empty())
	await wait_until(func(): return game.room.mode == Game.Room.Mode.GUEST and game.inventory.count(Inventory.LAMP) == 1, "refund delivered after room restart")
	assert(game.inventory.receive_refund(game.room.host_id, placed, Inventory.LAMP))
	assert(game.inventory.count(Inventory.LAMP) == 1 and not game.construction.rows.has(placed))
	await wait_until(func(): return game.inventory.count(Inventory.CRYSTAL_CARBINE)==1 and game.inventory.count(Inventory.CRYSTAL)==1,"offline personal boss reward delivered once")
	await wait_until(func(): return game.inventory.data.specimens.has(_read("gallery_posted")),"重进房间收到原标本")
	assert(game.inventory.data.specimens[_read("gallery_posted")].crew.has("builder"))
	await wait_until(func(): return game.room.actor_states.get("boss_report",{}).get("players",{}).get(stable_id,{}).get("status","")=="已领取","离线奖励的公示已更新")
	var roles: String=game.room.actor_states.boss_report.players[stable_id].actions
	assert("符石" in roles and "命中" not in roles)
	_mark("guest_refund")
	await wait_marker("done")

func guest_activities(id: String) -> void:
	game._walk_to(game.estate.ground(Game.Estate.HUNT_SITE) + Vector3.UP * .06)
	await create_timer(.27).timeout
	game._interact()
	await wait_until(func(): return game.activities.hunt_active and game.activities.hunt_left == 2, "guest hunt confirmation")
	await wait_marker("host_saw_guest_hunt")
	await clear_pack()
	await wait_until(func(): return game.activities.hunt_started and not game.activities.hunt_active, "guest saw their own hunt finish")
	game._walk_to(game.estate.ground(Game.Estate.RANGE_SITE) + Vector3.UP * .06)
	await create_timer(.27).timeout
	game._interact()
	await wait_until(func(): return game.activities.range_marks.has(id), "guest target round start")
	await wait_until(func(): return game.estate.targets.all(func(board: Node3D): return board._reset_left == 0.0),
		"shared targets finished resetting after the host's round", 3500)
	for board: Node3D in game.estate.targets:
		game._hit({"position": board.global_position, "collider": board}, 20)
	await wait_until(func(): return int(game.activities.range_marks.get(id, 0)) == 7, "guest target round finish")
	game._walk_to(game.activities.kart.position)
	await create_timer(.27).timeout
	game.activities.enter_car(game)
	assert(game.activities.car)
	game._walk_to(game.estate.ground(Game.Estate.RACE_SITE)+Vector3.UP*.07)
	await create_timer(.30).timeout
	game.activities.request(game,"race_begin")
	await wait_until(func(): return game.activities.races.has(id), "guest entered a timed race")
	await drive_guest_lap(id)
	await wait_marker("host_saw_guest_lap")
	assert(int(_read("host_saw_guest_lap")) == int(game.activities.races[id].time))
	print("SPACE_GUEST_ACTIVITIES_OK hunter, range and driven lap accepted by the host")
	game.activities.leave_car(game)

func _set_key(code: Key, down: bool) -> void:
	if down == bool(_keys.get(code, false)):
		return
	_keys[code] = down
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)

func drive_guest_lap(id: String) -> void:
	for checkpoint: int in Game.Activities.GATES:
		game._walk_to(game.estate.ground(Game.Estate.RACE_POINTS[checkpoint])+Vector3.UP*.07)
		await create_timer(.43).timeout
	await wait_until(func(): return int(game.activities.races[id].time)>0,"checkpoint order and driver time on LAN")

func clear_pack() -> void:
	var bank: Vector2=Game.Estate.Trails.TRAILS[0][-1]
	game._walk_to(game.estate.ground(bank+Vector2(2,3))+Vector3.UP*.07)
	await create_timer(.37).timeout
	game._equip(Game.Weapon.BOW)
	for animal: Node3D in game.activities._wolves.values():
		for skill in [Game.Skill.CHARGED,Game.Skill.NORMAL,Game.Skill.TECHNIQUE]:
			if not is_instance_valid(animal) or animal not in game._wildlings: break
			game.combat.active_skill=skill
			game._hit({"position":animal.position,"collider":animal},28)
			await create_timer(.13).timeout

func second_guest() -> void:
	await wait_marker("host_open")
	assert(game.room.join(endpoint).is_empty())
	await wait_until(func(): return game.room.mode==Game.Room.Mode.GUEST,"observer joined")
	_mark("observer_joined")
	await wait_marker("gallery_posted")
	game._walk_to(game.estate.ground(Game.Estate.STAND+Vector2(0,1.5)))
	game._update_location()
	game._interact()
	assert(game._page=="gallery" and not game.gallery.can_edit and not game.gallery.title.editable)
	assert(game.gallery.title.text=="好友一起留下的鹿角" and "builder" in game.gallery.origin.text)
	game._show("")
	_mark("viewed_plaque")
	await wait_marker("boss_open")
	var camp: Vector2=Game.Estate.Trails.TRAILS[3][-1]
	game._walk_to(game.estate.ground(camp+Vector2(16,0))+Vector3.UP*.08)
	await wait_until(func(): return game._wildlings.any(func(n): return n.kind==6),"observer saw giant")
	await wait_until(func(): return game.activities.marks.active.get(game.room.host_id,{}).get("title","")=="古岩巨像","观众收到首领标记")
	_mark("saw_boss")
	await wait_marker("guest_offline")
	await wait_marker("boss_defeated")
	assert(game.inventory.count(Inventory.CRYSTAL_CARBINE)==0 and game.inventory.count(Inventory.CRYSTAL)==0)
	var placed := _read("guest_placed")
	var row: Dictionary = game.construction.rows[placed]
	var there := game.construction.position_of(row)
	game._walk_to(game.estate.ground(there + Vector2(2, 1)) + Vector3.UP * .05)
	_mark("helper_ready", game.inventory.player_id())
	await wait_until(func(): return game.room.can_build(), "helper authorized")
	var report: Dictionary=game.room.actor_states.get("boss_report",{})
	assert(report.players.size()==2 and not report.players.has(game.inventory.player_id()))
	assert(report.players[game.room.host_id].items.any(func(item): return "古岩核心" in item))
	var shelf:=Game.Estate.STAND
	game._walk_to(game.estate.ground(shelf+Vector2(0,1.5)))
	await create_timer(.40).timeout
	var exhibit:=game.construction.nearest(shelf,.65)
	var serial:=_read("gallery_posted")
	game.room.submit("remove",exhibit,shelf,0,{"undoable":true})
	await wait_until(func(): return game.inventory.data.outbox.is_empty() and not game.construction.rows.has(exhibit),"暂存好友标本")
	game.room.submit("undo","",shelf,0)
	await wait_until(func(): return game.inventory.data.outbox.is_empty() and game.construction.rows.get(exhibit,{}).get("piece",{}).get("id","")==serial,"原标本与铭牌原位恢复")
	game.room.submit("remove",exhibit,shelf,0,{"undoable":true})
	game.room.submit("finish","",shelf,0)
	await wait_until(func(): return game.inventory.data.outbox.is_empty() and not game.construction.rows.has(exhibit),"为离线原主登记实物返还")
	game._walk_to(game.estate.ground(there+Vector2(2,1)))
	await create_timer(.4).timeout
	game.room.submit("remove", placed, there, 0)
	game.room.submit("remove", placed, there, 0)
	await wait_until(func(): return not game.construction.rows.has(placed) and game.inventory.data.outbox.is_empty(), "one removal")
	assert(game.inventory.count(Inventory.LAMP) == 0)
	_mark("helper_removed")
	await wait_marker("done")

func drive_to(p: Vector2) -> void:
	game._walk_to(game.estate.ground(p)+Vector3.UP*.08)
	game._update_location()

func host_outings(guest: String) -> void:
	var course:=game.outings.courses
	var start:=Vector2(-36,8)
	var gate:=Vector2(-46,12)
	var finish:=Vector2(-45,24)
	drive_to(start)
	game._toggle_build()
	game.hud.course_button.pressed.emit()
	course.begin("双人试车路线",2,"")
	var id:=str(course.draft.id)
	game.activities.kart.position=game.estate.ground(start)
	game.activities.enter_car(game)
	drive_to(gate)
	course.add_gate(false)
	drive_to(finish)
	course.add_gate(true)
	assert(not game.room.actor_states.manor_course_book.routes.has(id))
	drive_to(start)
	course.request_start(id,1,true)
	drive_to(gate)
	course.step()
	drive_to(finish)
	course.step()
	assert(course.book.routes.has(id))
	game.activities.leave_car(game)
	_mark("trial_published",id)
	await wait_until(func(): return course.book.records[id+"/1/2"].has(guest),"访客的有效完赛记录")
	var bell:=game.outings.bells
	drive_to(bell.SITE)
	bell.ask("bell_start",{"duo":true})
	await wait_until(func(): return bell.state.phase=="bell","访客加入钟声接力")
	bell.ask("bell_strike",{"note":2})
	await wait_until(func(): return int(bell.state.round)==1 and bell.state.phase=="shoot","访客接射完毕并在第二轮选钟")
	assert(bell.shooter()==game.inventory.player_id() and bell.ringer()==guest)
	for target in bell.state.seq.duplicate():
		var plate=game.estate.targets[int(target)]
		game._hit({"position":plate.global_position,"collider":plate},10)
	assert(bell.state.phase=="done" and int(bell.state.best)==6)
	var evidence_path:=OS.get_environment("LAKESIDE_FRAME_FIXTURE")
	if not evidence_path.is_empty():
		var shot:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(evidence_path))
		game.outings.photos.hang(shot)
	var fish:=game.outings.fish
	drive_to(fish.BANKS[0])
	fish.cast(0)
	for i in 1500:
		if fish.stage=="bite": fish.press(true)
		if fish.stage=="reeling":
			if fish.tension>.76: fish.press(false)
			elif fish.tension<.32: fish.press(true)
		fish.step(.025)
		if not fish.active(): break
	assert(not fish.shown.is_empty())
	await wait_marker("visited_aquarium")

func guest_outings(actor: String) -> void:
	await wait_marker("trial_published")
	var course:=game.outings.courses
	var id:=_read("trial_published")
	await wait_until(func(): return course.book.routes.has(id),"访客收到已试跑路线")
	assert(not game.room.can_build() and not game.hud.course_button.visible)
	var gates:Array=course.revision(id,1).gates
	game.activities.kart.position=game.estate.ground(course.point(gates[0]))
	drive_to(course.point(gates[0]))
	game.activities.enter_car(game)
	await create_timer(.3).timeout
	course.request_start(id,1,false)
	await wait_until(func(): return course.standings.has(actor),"房主认可访客起跑")
	for i in range(1,gates.size()):
		drive_to(course.point(gates[i]))
		await create_timer(.31).timeout
	await wait_until(func(): return course.book.records[id+"/1/2"].has(actor),"访客收到自己的成绩")
	game.activities.leave_car(game)
	var bell:=game.outings.bells
	drive_to(bell.SITE+Vector2(0,2))
	await create_timer(.3).timeout
	await wait_until(func(): return bell.state.get("phase")=="invite","好友邀请接力")
	bell.ask("bell_join")
	await wait_until(func(): return bell.state.get("phase")=="shoot","房主敲钟，访客接射")
	assert(bell.shooter()==actor)
	for i in 3:
		var index:=int(bell.state.seq[i])
		var plate=game.estate.targets[index]
		game._hit({"position":plate.global_position,"collider":plate},20)
		await wait_until(func(): return int(bell.state.round)==1 or int(bell.state.step)>i,"次序命中")
	assert(bell.ringer()==actor)
	bell.ask("bell_strike",{"note":1})
	await wait_until(func(): return bell.state.get("phase")=="done","双人交换角色后完赛")
	assert(game.inventory.preference("bell_best",0)==6)
	var fish:=game.outings.fish
	await wait_until(func(): return not fish.shown.is_empty(),"访客看见房主的渔获")
	drive_to(fish.TANK+Vector2(0,1.2))
	game._interact()
	assert(game._page=="fishing" and fish.shown.catcher=="host" and is_instance_valid(fish.resident))
	game._show("")
	var evidence_path:=OS.get_environment("LAKESIDE_FRAME_FIXTURE")
	if not evidence_path.is_empty():
		var shot:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(evidence_path))
		var photos:=game.outings.photos
		await wait_until(func(): return photos.hanging.get("jpeg","")==shot.jpeg,"访客收到房主实拍照片")
		drive_to(photos.FRAME_SITE+Vector2(0,1.2))
		game._interact()
		assert(game._page=="album" and photos.frame_surface.material_override.albedo_texture.get_size()==Vector2(512,288))
		photos.hang({})
		assert(photos.hanging.jpeg==shot.jpeg)
		game._show("")
	_mark("visited_aquarium")

func boss_host(guest: String) -> void:
	var camp: Vector2=Game.Estate.Geo.CAMPS[3]
	game._walk_to(game.estate.ground(camp)+Vector3.UP*.06)
	game._update_location()
	game.activities.request(game,"hunt_begin")
	game._walk_to(game.estate.ground(Game.Estate.Trails.TRAILS[3][-1]+Vector2(4,7))+Vector3.UP*.06)
	assert(game.activities.hunt_active)
	var boss=game._wildlings.filter(func(n): return n.kind==6)[0]
	game._equip(Game.Weapon.BOW)
	game.combat.active_skill=Game.Skill.CHARGED
	game._hit({"position":boss.position,"collider":boss},47)
	for attempt in 18:
		if not game.outings.runes.state.is_empty(): break
		game.health=100
		game.combat.active_skill=Game.Skill.NORMAL if attempt%2 else Game.Skill.CHARGED
		game._hit({"position":boss.position,"collider":boss},47)
		await create_timer(.42).timeout
	assert(game.outings.runes.blocked(boss.get_meta("space_wolf")) and boss.health*2==boss.maximum)
	game.activities.request(game,"party_mark",{"type":"猎物","animal":boss.get_meta("space_wolf")})
	_mark("boss_open")
	await wait_marker("saw_boss")
	await wait_until(func(): return boss.participants.has(guest),"guest contributed before disconnecting")
	_mark("boss_tagged")
	await wait_marker("guest_offline")
	assert(int(boss.roles[guest].runes)==1 and not boss.roles[guest].has("hits"))
	var runes:=game.outings.runes
	game._walk_to(game.estate.ground(runes.point(runes.state.points[1]))+Vector3.UP*.08)
	game._interact()
	assert(runes.state.is_empty())
	for attempt in 23:
		if not is_instance_valid(boss) or boss not in game._wildlings: break
		game.health=100
		game.combat.active_skill=Game.Skill.CHARGED
		game._hit({"position":boss.position,"collider":boss},47)
		await create_timer(.7).timeout
	assert(game.inventory.count(Inventory.CRYSTAL)==1 and game.inventory.count(Inventory.CRYSTAL_CARBINE)==1)
	assert(game.inventory.data.hunting_rewards.values().any(func(v): return v.owner==guest))
	_mark("boss_defeated")
