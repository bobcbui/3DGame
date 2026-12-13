extends SceneTree
## Packaged desktop benchmark. Supply host|guest|spectator and a shared temporary directory.
const Game := preload("res://games/princess/princess_session.gd")
const Estate := Game.Estate
var game: Game
var folder: String
var role: String
var samples := {}
var keys := {}

func _initialize() -> void:
	var args:=OS.get_cmdline_user_args()
	role=args[0]
	folder=args[1]
	run.call_deferred()

func run() -> void:
	game=preload("res://games/princess/game.tscn").instantiate()
	game.profile_path=folder.path_join(role+".json")
	root.add_child(game)
	if not game.initial_content_built:
		await game.initial_content_ready
	for i in 10: await physics_frame
	if role!="host":
		await guest()
		return
	game.estate.clock.follow_host(23.0)
	game._update_daylight(0, true)
	assert(game.estate.lighting.lamp_strength > .99)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps=0
	var surface:=game.viewport.get_parent() as SubViewportContainer
	surface.stretch=false
	game.viewport.size=Vector2i(1920,1080)
	assert(game.viewport.msaa_3d==Viewport.MSAA_2X and is_equal_approx(game.viewport.scaling_3d_scale,1.0))
	game._focused=true
	game._locked=true
	game._walk_to(game.estate.ground(Estate.RACE_SITE)+Vector3.UP*.08)
	game._update_location()
	game.activities.kart.position=game.player.position
	game.activities.enter_car(game)
	assert(game.activities.car)
	game.activities.heading=0
	game._update_location()
	press(KEY_W,true)
	await measure("高速驾驶")
	press(KEY_W,false)
	game.activities.leave_car(game)
	game._mount()
	assert(game.mounted)
	var hill:=Vector2(-186,-1235)
	game._walk_to(game.estate.ground(hill)+Vector3.UP*.08)
	press(KEY_W,true)
	press(KEY_SHIFT,true)
	await measure("骑行切区")
	press(KEY_W,false)
	press(KEY_SHIFT,false)
	game._dismount(true)
	assert(game.room.host(31217).is_empty())
	write("address",game.room.address)
	var deadline:=Time.get_ticks_msec()+24000
	while game.room.members.size()<3 and Time.get_ticks_msec()<deadline: await process_frame
	assert(game.room.members.size()==3)
	var camp: Vector2=Estate.Geo.CAMPS[3]
	game._walk_to(game.estate.ground(camp)+Vector3.UP*.05)
	game.activities.request(game,"hunt_begin")
	game._walk_to(game.estate.ground(Estate.Trails.TRAILS[3][-1]+Vector2(3,7))+Vector3.UP*.05)
	write("boss","ready")
	await measure("三人首领战")
	var fought := false
	for enemy in game._wildlings:
		if enemy.kind==6 and enemy.health<enemy.maximum and enemy.participants.size()>0: fought=true
	assert(fought, "首领实际受击并记录参战者")
	write("done","ok")
	write("metrics.json",JSON.stringify(samples,"  "))
	print("ESTATE_BENCH_OK ",game.viewport.size," ",RenderingServer.get_video_adapter_name()," ",samples)
	for i in 20: await process_frame
	quit()

func guest() -> void:
	while not FileAccess.file_exists(folder.path_join("address")): await create_timer(.12).timeout
	assert(game.room.join(FileAccess.get_file_as_string(folder.path_join("address"))).is_empty())
	while game.room.mode!=Game.Room.Mode.GUEST: await process_frame
	var camp: Vector2=Estate.Trails.TRAILS[3][-1]
	game._walk_to(game.estate.ground(camp+Vector2(-4 if role=="guest" else 8,0))+Vector3.UP*.05)
	while not FileAccess.file_exists(folder.path_join("done")):
		if role=="guest":
			for n in game._wildlings:
				if n.kind==6 and n.health>n.maximum*.42:
					game.combat.active_skill=Game.Skill.NORMAL
					game._hit({"position":n.position,"collider":n},28)
		await create_timer(1.2).timeout
	quit()

func measure(section: String) -> void:
	var travel_start:=game.player.position
	var timed:=PackedFloat64Array()
	var end_warm:=Time.get_ticks_msec()+2400
	while Time.get_ticks_msec()<end_warm: await process_frame
	var start:=Time.get_ticks_usec()
	var last:=start
	while last-start<12000000:
		await process_frame
		var now:=Time.get_ticks_usec()
		timed.append((now-last)/1000.0)
		last=now
		if section=="高速驾驶":
			var to_next:=Vector2(-56,-450)-Vector2(game.player.position.x,game.player.position.z)
			var desired:=atan2(-to_next.x,-to_next.y)
			press(KEY_A,angle_difference(game.activities.heading,desired)>.08)
			press(KEY_D,angle_difference(game.activities.heading,desired)<-.08)
		elif section=="三人首领战":
			game.health=100
			for animal in game._wildlings:
				if animal.kind==6:
					var v:=animal.global_position+Vector3.UP*1.3-game.camera.global_position
					game.yaw=atan2(-v.x,-v.z)
					game.pitch=-atan2(v.y,Vector2(v.x,v.z).length())
	press(KEY_A,false)
	press(KEY_D,false)
	timed.sort()
	var avg:=timed.size()*1000000.0/(last-start)
	var p95:=timed[mini(timed.size()-1,ceili(timed.size()*.95)-1)]
	var tail_count:=maxi(1,ceili(timed.size()*.05))
	var tail_ms:=0.0
	for index in range(timed.size()-tail_count,timed.size()): tail_ms+=timed[index]
	var travel:=travel_start.distance_to(game.player.position)
	samples[section]={"frames":timed.size(),"average_fps":snappedf(avg,.1),"p95_ms":snappedf(p95,.01),"slowest_5pct_mean_ms":snappedf(tail_ms/tail_count,.01),"distance_m":snappedf(travel,.1)}
	print("ESTATE_BENCH ",section," ",samples[section])
	if section=="高速驾驶": assert(game.activities.car and travel>140)
	if section=="骑行切区":
		assert(game.mounted and travel>110)
		assert(Estate.Geo.biome(Vector2(travel_start.x,travel_start.z))!=Estate.Geo.biome(Vector2(game.player.position.x,game.player.position.z)))

func press(code: Key,down: bool) -> void:
	if keys.get(code,false)==down: return
	keys[code]=down
	var event:=InputEventKey.new()
	event.keycode=code
	event.physical_keycode=code
	event.pressed=down
	Input.parse_input_event(event)

func write(key: String,value: String) -> void:
	var file:=FileAccess.open(folder.path_join(key),FileAccess.WRITE)
	file.store_string(value)
	file.close()

