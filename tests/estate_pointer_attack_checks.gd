extends "res://tests/estate_ranged_checks.gd"
## Real input, camera, terrain and collisions. Hold the animals still to
## separate pointer selection errors from movement between two presses.
const KEYS:=[KEY_F1,KEY_F2,KEY_F3]
var folder:=""

func reset_weapon(slot:int) -> void:
	game.combat.clear()
	game.combat.advance_timers(2.)
	key(KEYS[slot])
	game.combat.advance_timers(2.)
	game._refresh()
	assert(not game.hud.find_child("GameAimReticle",true,false))

func snap(label:String) -> void:
	if folder.is_empty() or DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_jpg(folder.path_join(label+".jpg"),.96)==OK)

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if not args.is_empty():
		folder=args[0]
		assert(DirAccess.make_dir_recursive_absolute(folder)==OK)
	assert(Game.Profile.write(Game.Profile.defaults(),file)==OK)
	assert(Game.Inventory.new(file).set_preference(Game.WorldSeed.KEY,2013534544))
	await start()
	game.estate.clock.follow_host(15.5)
	game._walk_to(ground(0,0)+Vector3.UP*.08)
	game.pitch=.31
	game._update_camera(1.)
	await frames(20)
	game.set_physics_process(false)
	var combat:=game.combat
	var at:=game.player.global_position
	for weapon in 3:
		for side:float in [-1.,1.]:
			reset_weapon(weapon)
			var pixel:=Vector2(game.viewport.size)*Vector2(.5+side*.24,.39)
			var event:=InputEventMouseMotion.new()
			event.position=pixel*root.get_visible_rect().size/Vector2(game.viewport.size)
			game._input(event)
			assert(game._attack_pixel().distance_to(pixel)<.01)
			var aim:=combat.free_aim(game,pixel)
			var desired:=(aim-at).slide(Vector3.UP).normalized()
			assert(desired.x*side>.15)
			if weapon==Game.Weapon.STAFF and side<0.: await snap("staff-idle")
			tap_skill(KEY_E)
			var error:=absf(angle_difference(atan2(desired.x,desired.z),combat._turn_to))
			print("EMPTY ",weapon," side=",side," error=",error," target=",combat.target)
			assert(combat.remaining(0)>0. and not combat.target and not combat.automatic)
			assert(error<.004 and not game.hud.find_child("GameAimReticle",true,false))
			if weapon!=Game.Weapon.SWORD:
				var field:=game.estate.outside
				await frames(ceili(Game.Combat.Fx.release_time(weapon==Game.Weapon.BOW)*60.)+4)
				var bolt:=field.get_node("FlyingLight") as Node3D
				assert(bolt and (-bolt.global_basis.z).slide(Vector3.UP).normalized().dot(desired)>.985)
				# A free cast must not leave a camera-facing dial over the hand.
				assert(not field.has_node("SpellLight"))
				await snap("free-%d-%d"%[weapon,side])
				await frames(44)
	var left:=game.activities._spawn_wolf(game,5921,ground(-1.65,-4.2),5,18)
	var right:=game.activities._spawn_wolf(game,5922,ground(3.70,-10.8),5,18)
	await frames(3)
	reset_weapon(Game.Weapon.BOW)
	point(combat.aim_point(left))
	key(KEY_TAB)
	combat.target=left
	var near_hp:=left.health
	var far_hp:=right.health
	point(combat.aim_point(right))
	key(KEY_E)
	assert(combat.target==right and right.health<far_hp and left.health==near_hp)
	print("POINTER direct right past close left ",far_hp-right.health)
	await snap("right")
	far_hp=right.health
	point(combat.aim_point(left))
	# Subsequent attacks of one held key follow a moving hand.
	combat.tick(game,.67)
	assert(combat.target==left and left.health<near_hp and right.health==far_hp)
	release_skill(KEY_E)
	assert(not combat.automatic)
	near_hp=left.health
	reset_weapon(Game.Weapon.STAFF)
	combat.target=left
	# Point at grass along the lane, well short of the rear target.
	point(ground(1.85,-5.4))
	tap_skill(KEY_E)
	print("POINTER ground lane right ",far_hp-right.health)
	assert(combat.target==right and right.health<far_hp and left.health==near_hp)
	far_hp=right.health
	combat.advance_timers(1.)
	point(combat.aim_point(left))
	tap_skill(KEY_E)
	assert(combat.target==left and left.health<near_hp and right.health==far_hp)
	near_hp=left.health
	point(combat.aim_point(right))
	# Session physics is paused. Advance the host's per-target cooldown
	# clock with the combat clock, as a real tick does.
	game.activities._hunt_clock+=.90
	combat.tick(game,.90)
	assert(combat.automatic and combat.target==right and right.health<far_hp and left.health==near_hp)
	far_hp=right.health
	# A previously selected enemy must not steal an empty cast.
	combat.advance_timers(1.)
	point(ground(4.5,-2.2))
	tap_skill(KEY_E)
	assert(not combat.target and not combat.automatic and combat.remaining(0)>0.)
	assert(left.health==near_hp and right.health==far_hp)
	var wall:=StaticBody3D.new()
	var box:=BoxShape3D.new()
	box.size=Vector3(3.,6.,.3)
	var collision:=CollisionShape3D.new()
	collision.shape=box
	wall.add_child(collision)
	game.estate.outside.add_child(wall)
	wall.global_position=ground(2.42,-7.)
	await frames(3)
	reset_weapon(Game.Weapon.BOW)
	point(combat.aim_point(right))
	tap_skill(KEY_E)
	assert(right.health==far_hp and not combat.target)
	wall.free()
	reset_weapon(Game.Weapon.SWORD)
	left.global_position=ground(-1.1,-1.7)
	right.global_position=ground(1.1,-1.7)
	await frames(3)
	point(combat.aim_point(right))
	tap_skill(KEY_E)
	assert(right.health<far_hp and left.health==near_hp and combat.target==right)
	reset_weapon(Game.Weapon.SWORD)
	combat.target=left
	point(combat.aim_point(right))
	key(KEY_2)
	assert(game._zone and game._zone.shape==Area.Shape.SELF)
	var center:=game._zone.point
	release(KEY_2)
	assert(center.distance_to(at)<.25 and sin(combat._turn_to)>.25)
	print("ESTATE_POINTER_ATTACK_OK free, previous selection, hold, automatic, ground lane, occlusion, sword, self")
	game.free()
	quit()
