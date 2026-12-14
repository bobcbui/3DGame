extends "res://tests/estate_sandbox_checks.gd"

const ORIGIN:=Vector2(-62,-590)
const FOE:=82716
const STEP:=1./60.

func frames(n:int) -> void:
	for i in n: await physics_frame

func release_at(code:Key,point:Vector3) -> void:
	key(code)
	var motion:=InputEventMouseMotion.new()
	motion.position=game.camera.unproject_position(point)*root.get_visible_rect().size/Vector2(game.viewport.size)
	game._input(motion)
	assert(game._zone and game._zone.allowed)
	var up:=InputEventKey.new()
	up.physical_keycode=code
	game._input(up)
	assert(not game._zone)

func run() -> void:
	assert(Game.Profile.write(Game.Profile.defaults(),file)==OK)
	assert(Game.Inventory.new(file).set_preference(Game.WorldSeed.KEY,2013534544))
	await start()
	game._walk_to(game.estate.ground(ORIGIN)+Vector3.UP*.08)
	game.pitch=.275
	game._update_camera(1.)
	await frames(20)
	var at:=game.estate.ground(ORIGIN+Vector2(2.6,-11.))
	var wolf:=game.activities._spawn_wolf(game,FOE,at,5,8)
	var combat:=game.combat
	var hp:=wolf.health
	key(KEY_F3)
	key(KEY_TAB)
	assert(combat.target==wolf)
	tap_skill(KEY_E)
	assert(wolf.health==hp-30)
	assert(combat.target_health(wolf)==hp)
	var field:=game.estate.outside
	assert(field.has_node("GatherLight") and not field.has_node("FlyingLight"))
	await frames(9)
	assert(not field.has_node("FlyingLight"))
	tap_skill(KEY_1)
	assert(combat.queued_slot==1 and combat.remaining(1)==0.)
	await frames(4)
	assert(field.has_node("FlyingLight") and combat.target_health(wolf)==hp)
	var bars:=game.cues._bars
	assert(bars._selected.unit==wolf and bars._selected.remaining<=0.)
	var arrow:=field.get_node("FlyingLight") as MeshInstance3D
	assert(arrow.get_aabb().end.z<.26 and arrow.get_aabb().position.z<-.24)
	assert((-arrow.global_basis.z).dot(arrow.global_position.direction_to(combat.aim_point(wolf)))>.99)
	await frames(11)
	assert(combat.target_health(wolf)==hp-30)
	assert(bars._selected.remaining>0. and bars._selected.trailing>float(hp-30)/hp)
	assert(bars.crown(wolf)>1.6)
	assert(game.hud.target_name.text==combat.caption() and is_equal_approx(game.cues._recent,float(hp-30)/hp))
	assert(combat.queued_slot<0 and wolf.health==hp-87 and combat.remaining(1)>0.)
	key(KEY_F2)
	await frames(4)
	release_at(KEY_3,at)
	assert(combat.queued_slot==3 and combat.remaining(3)==0.)
	var saved:=combat._queued_area.point
	var m:=InputEventMouseMotion.new()
	m.position=Vector2(14,28)
	game._input(m)
	await frames(15)
	assert(combat.queued_slot<0 and wolf.health==hp-152 and wolf.burn_left>0.)
	assert(game.estate.outside.get_node("FireBloom").global_position.distance_to(saved)<.5)
	assert(not field.get_node("FireBloom").visible and combat.target_health(wolf)==hp-87)
	assert(not wolf.get_node("BurnEmbers").visible and "灼烧" not in wolf.combat_hint())
	assert(game.combat_audio._cache.has(&"fire") and game.combat_audio._cache.has(&"bow"))
	game.set_physics_process(false)
	# A queued ability is cancellable, never paid for on release or on switching.
	for action in ["mouse","escape","weapon","dodge","menu"]:
		combat._swing=.1
		release_at(KEY_1,at)
		var queued:=combat._queued_area
		assert(is_instance_valid(queued) and not queued.visible)
		match action:
			"mouse":
				var mouse:=InputEventMouseButton.new()
				mouse.pressed=true
				mouse.button_index=MOUSE_BUTTON_RIGHT
				game._input(mouse)
				mouse.pressed=false
				game._input(mouse)
			"escape": key(KEY_ESCAPE)
			"weapon":
				key(KEY_F1)
				key(KEY_F2)
			"dodge": key(KEY_V)
			"menu":
				key(KEY_M)
				key(KEY_ESCAPE)
		assert(combat.queued_slot<0 and queued.is_queued_for_deletion())
		combat.tick(game,.4)
		assert(combat.remaining(1)==0. and wolf.health==hp-152)
	game._assign_skill(7,7)
	tap_skill(KEY_5)
	assert(combat.guard>0. and combat.remaining(7)>0.)
	game._assign_skill(7,10)
	await frames(3)
	assert(game.player.has_node("StarWard"))
	await frames(22)
	assert(field.get_node("FireBloom").visible and combat.target_health(wolf)==wolf.health)
	assert(wolf.get_node("BurnEmbers").visible and "灼烧" in wolf.combat_hint())
	combat.receive_hit(game,27)
	assert(game.health==91 and game.combat_audio._cache.has(&"block"))
	combat.tick(game,4.1)
	await frames(3)
	assert(not game.player.has_node("StarWard"))
	for i in 3: combat.receive_hit(game,27)
	assert(game.health==10 and game.cues._fly.back().caption=="−81（3击）")
	assert(game.cues._fly[-2].caption=="格挡  −9")
	wolf.position=game.player.position+Vector3.FORWARD*2.
	wolf.warmup=.35
	key(KEY_V)
	for i in 6: game.combat.step_foe(game,wolf,STEP)
	assert(game.combat_audio._cache.has(&"wolf") and game.combat_audio._growls.size()==1)
	assert(wolf.telegraph.visible and is_equal_approx(wolf.telegraph.mesh.size.x,2.*(wolf.attack_range+wolf.REACH_MARGIN)))
	wolf.warmup=.005
	game.combat.step_foe(game,wolf,STEP)
	assert(game.health==10 and not wolf.telegraph.visible)
	assert(game.cues._fly.back().caption=="闪避")
	combat.tick(game,.5)
	var visual:=wolf.visual
	game.activities._advance_animal(game,FOE,3.1)
	if game.activities.animal(FOE): game.activities._apply_damage(game,FOE,wolf,100,2,0)
	assert(not game.activities.animal(FOE) and visual.is_inside_tree() and visual.has_meta("defeated"))
	await frames(104)
	assert(not is_instance_valid(visual) and game.cues._fly.is_empty())
	assert(bars._list.is_empty())
	# Recast Twin Stars on the same creature long before its four-second
	# cooldown. Both the hotbar and the host must accept exactly one reset.
	key(KEY_F3)
	var boss_target:=game.activities._spawn_wolf(game,FOE,at,Game.Wildling.TIGER,18)
	combat.target=boss_target
	var initial:=boss_target.health
	var expected:=game.armory.pve_damage("bow",57)
	tap_skill(KEY_1)
	assert(boss_target.health==initial-expected,"Expected %d got %d, slot %d, cooldown %.2f"%[expected,initial-boss_target.health,combat.equipped,combat.remaining(1)])
	combat.tick(game,.38)
	game._assign_skill(7,9)
	tap_skill(KEY_5)
	assert(combat.resonance>0. and combat.remaining(1)==0.)
	game._assign_skill(7,10)
	tap_skill(KEY_1)
	assert(boss_target.health==initial-2*expected)
	var wire:=Game.Combat.WIRE_WEAPONS[Game.Weapon.BOW]
	game.activities.request(game,"hunt_resonance",{"weapon":wire})
	game.activities.request(game,"hunt_hit",{"id":FOE,"weapon":wire,"skill":1})
	assert(boss_target.health==initial-2*expected)
	game.activities._remove_wolf(game,FOE)
	var state:=[at,0.,65,5,8,at,0.,0.]
	game.activities._receive_snapshot(game,"residents",{-93801:state+[{"windup":.4,"burn":1.4}]})
	var echo:=game.activities.animal(-93801)
	var calls:=[0]
	echo.bite_warning.connect(func(_source): calls[0]+=1)
	echo.follow_echo(.1)
	assert(echo.telegraph.visible and echo.burn_left>0. and calls[0]==1)
	# A delayed windup sample should not repeat the call after local expiry.
	echo.follow_echo(.32)
	assert(not echo.telegraph.visible)
	game.activities._receive_snapshot(game,"residents",{-93801:state+[{"windup":.21}]})
	echo.follow_echo(.02)
	assert(calls[0]==1 and echo.telegraph.visible)
	game.activities._receive_snapshot(game,"residents",{-93801:state})
	echo.follow_echo(.1)
	assert(not echo.telegraph.visible and echo.burn_left==0.)
	# A visitor sees the host's locked direction even while the body
	# catches up. Old frames may end in a burn dictionary instead of count.
	var boss:=[at,.8,564,Game.Wildling.TIGER,18,at,Game.Wildling.TigerMove.WARN,.62,20.,0.,0.]
	game.activities._receive_snapshot(game,"residents",{-93802:boss+[{"burn":1.4}]})
	var tiger:=game.activities.animal(-93802)
	tiger.follow_echo(.02)
	assert(tiger.pounces==0 and tiger.burn_left>0.)
	var locked:=at+Vector3.RIGHT*3.
	boss[0]=locked
	boss[1]=-1.2
	game.activities._receive_snapshot(game,"residents",{-93802:boss+[1]})
	tiger.follow_echo(.02)
	assert(tiger.pounces==1 and tiger.burn_left==0. and tiger.warning_progress()<.04)
	assert(tiger.telegraph.global_position.is_equal_approx(locked) and tiger.position.distance_to(locked)>1.)
	assert(tiger.telegraph.global_basis.z.is_equal_approx(Vector3.BACK.rotated(Vector3.UP,-1.2)))
	var strip:=tiger.telegraph.mesh
	tiger.follow_echo(.05)
	assert(tiger.telegraph.mesh==strip)
	game.free()
	print("ESTATE_COMBAT_RESPONSE_OK buffered shots, fixed ground, cancellation, guard, evade, cleanup, remote warning")
	quit()
