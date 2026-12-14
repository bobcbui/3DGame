extends "res://tests/estate_combat_playtest.gd"
## Exercise input through the actual session and character. The timing checks
## use --fixed-fps 60 and the same grove as the interactive replay.
func frames(n:int) -> void:
	for i in n: await physics_frame

func tap(token:String) -> void:
	press(token,true)
	press(token,false)

func run() -> void:
	create_timer(85,true,false,true).timeout.connect(func(): quit(1))
	assert(Game.Profile.write(Game.Profile.defaults(),file)==OK)
	assert(Game.Inventory.new(file).set_preference(Game.WorldSeed.KEY,2013534544))
	await start()
	game._walk_to(game.estate.ground(FIELD)+Vector3.UP*.08)
	await frames(32)
	game._focused=true
	game._sync_lock()
	var at:=game.estate.ground(FIELD+Vector2(2.6,-11.))
	var unit:=game.activities._spawn_wolf(game,ID,at,5,8)
	var combat:=game.combat
	var angle:=game.yaw
	var pitch:=game.pitch
	tap("Tab")
	assert(combat.target==unit)
	tap("E")
	await frames(34)
	# A sword swing in empty space is legal, its failed automatic follow-up
	# may not consume the first press after switching loadouts.
	assert(combat.automatic and combat._swing<=0. and unit.health==unit.maximum)
	tap("F3")
	tap("1")
	assert(combat.remaining(1)>0. and unit.health==unit.maximum-57)
	await frames(28)
	tap("E")
	assert(combat.automatic)
	press("S",true)
	for i in 87:
		await physics_frame
		frame+=1
		_track_aim()
		assert(is_equal_approx(game.yaw,angle) and is_equal_approx(game.pitch,pitch))
	press("S",false)
	assert(_tracking and _turn_peak<12. and _error_peak<14.)
	print("AUTO_STRAFE peak %.2f error %.2f"%[_turn_peak,_error_peak])
	await frames(10)
	# Both inputs keep automatic attacks and only spend endurance on success.
	tap("V")
	assert(combat.motion_left>0. and combat.automatic)
	await frames(27)
	tap("D")
	await frames(2)
	tap("D")
	assert(combat.motion_left>0. and combat.automatic)
	await frames(22)
	assert(combat.endurance<combat.DASH_COST)
	tap("V")
	assert(combat.motion_left<=0. and combat.automatic)
	tap("E")
	assert(not combat.automatic)
	game._assign_skill(7,8)
	press("4",true)
	assert(game._zone)
	tap("V")
	assert(game._zone)
	tap("5")
	assert(game._zone and combat.remaining(8)==0.)
	# The active ground preview consumes other skill keys. Cancel it and
	# restore stamina, then double-tap through a fresh preview.
	tap("RMB")
	press("4",false)
	tap("5")
	assert(combat.endurance>=combat.DASH_COST and combat.remaining(8)>0.)
	game._assign_skill(7,10)
	press("4",true)
	tap("A")
	await frames(2)
	tap("A")
	press("4",false)
	assert(not game._zone and combat.motion_left>0. and combat.remaining(4)==0.)
	await frames(10)
	tap("2")
	assert(combat.queued_slot==2 and combat.remaining(2)==0.)
	await frames(10)
	assert(combat.queued_slot==-1 and combat.remaining(2)>0.)
	# Exercise a deliberate manual reversal without moving the camera.
	await frames(42)
	game._walk_to(game.estate.ground(FIELD)+Vector3.UP*.08)
	await frames(20)
	game.combat.clear()
	tap("F1")
	var before:=game.character.rotation.y
	var camera_yaw:=game.yaw
	var forward:=game.character.global_basis.z.normalized()
	game.combat.cast(game,0,true,game.player.global_position-forward*3.+Vector3.UP)
	var last:=game.character.rotation.y
	assert(absf(angle_difference(before,last))<.01)
	var peak:=0.
	for i in 9:
		await physics_frame
		var now:=game.character.rotation.y
		peak=maxf(peak,absf(angle_difference(last,now)))
		last=now
	assert(peak<.48 and game.character.global_basis.z.normalized().dot(forward)<-.995)
	assert(is_equal_approx(camera_yaw,game.yaw))
	print("MANUAL_TURN peak %.2f deg/frame"%rad_to_deg(peak))
	if not await check_orbit_actions():
		quit(1)
		return
	game.free()
	print("ESTATE_STRAFE_OK steering, swap, both dodge inputs, failed dodge and follow-up")
	quit()

func check_orbit_actions() -> bool:
	var hero:=game.combat
	await frames(22)
	hero.clear()
	if is_instance_valid(game.activities.animal(ID)): game.activities._remove_wolf(game,ID)
	hero.endurance=100.
	game._walk_to(game.estate.ground(FIELD)+Vector3.UP*.08)
	await frames(12)
	var initial:=game.character.rotation.y
	var camera_start:=game.yaw
	point_at(Vector2(.38,.37))
	tap("V")
	assert(hero.motion_left>0.)
	press("RMB",true)
	point_at(Vector2(.65,.37))
	assert(game._steer_with_camera() and absf(angle_difference(camera_start,game.yaw))>.1)
	for frame in 17:
		await physics_frame
		assert(absf(angle_difference(initial,game.character.rotation.y))<.001)
	await physics_frame
	var resume:=absf(angle_difference(initial,game.character.rotation.y))
	assert(resume>.01 and resume<=Game.CAMERA_TURN_SPEED/60.+.001)
	# Keep orbiting through a lunge aimed across the camera axis.
	var across:=Vector3.RIGHT.rotated(Vector3.UP,game.yaw)
	hero.cast(game,1,true,game.player.global_position+Vector3.UP*1.32+across*5.)
	assert(hero.motion_left>0. and not hero.evasive)
	var heading:=hero.motion
	await frames(10)
	assert(hero.motion_left>0. and game.character.global_basis.z.normalized().dot(heading)>.999)
	await frames(20)
	# An in-place cut has no travel to hold its heading. Orbiting should
	# still let it contact the same point as the hit test and blade trail.
	hero.cast(game,0,true,game.player.global_position+Vector3.UP*1.32-across*1.8)
	var pose:Game.Combat.Fx.Pose=game.character.motion.combat
	assert(pose.kind=="slash" and game._steer_with_camera())
	await frames(ceili(Game.Combat.Fx.Pose.DURATIONS.slash*Game.Combat.Fx.Pose.CONTACT*60.))
	var alignment:=game.character.global_basis.z.normalized().dot(-across)
	print("ORBIT_SLASH alignment=",alignment," phase=",pose.progress())
	assert(alignment>.999)
	await frames(19)
	assert(absf(angle_difference(game.character.rotation.y,game.yaw+PI))<.001)
	var unit:=game.activities._spawn_wolf(game,ID+1,game.estate.ground(FIELD+Vector2(-7.,-11.)),5,8)
	for weapon in ["F3","F2"]:
		tap(weapon)
		hero.target=unit
		hero.cast(game,0,true)
		var locked:=hero._turn_to
		var gap:=hero.aim_point(unit)-game.player.global_position
		assert(absf(angle_difference(locked,atan2(gap.x,gap.z)))<.001)
		var release:=Game.Combat.Fx.release_time(weapon=="F3")
		assert(hero.remaining(0)>0. and game._steer_with_camera())
		await frames(ceili(release*60.))
		assert(absf(angle_difference(locked,game.character.rotation.y))<.001)
		await frames(19)
		assert(absf(angle_difference(game.character.rotation.y,game.yaw+PI))<.001)
	press("RMB",false)
	print("ORBIT_ACTIONS dodge, lunge, stationary cut, bow and staff releases")
	return true
