extends "res://tests/estate_sandbox_checks.gd"
## Exercise mouse-before-key, blocked lanes, moving targets and real-time visual delays.
const FIELD:=Vector2(-62,-590)
const Area:=Game.Combat.AreaPreview

func frames(count:int) -> void:
	for i in count: await physics_frame

func ground(x:float,z:float) -> Vector3:
	return game.estate.ground(FIELD+Vector2(x,z))

func point(at:Vector3) -> void:
	var motion:=InputEventMouseMotion.new()
	motion.position=game.camera.unproject_position(at)*root.get_visible_rect().size/Vector2(game.viewport.size)
	game._input(motion)

func release(code:Key) -> void:
	var up:=InputEventKey.new()
	up.physical_keycode=code
	game._input(up)
	assert(not game._zone)

func run() -> void:
	assert(Game.Profile.write(Game.Profile.defaults(),file)==OK)
	assert(Game.Inventory.new(file).set_preference(Game.WorldSeed.KEY,2013534544))
	await start()
	game._walk_to(ground(0,0)+Vector3.UP*.08)
	game.pitch=.28
	game._update_camera(1.)
	await frames(18)
	game.set_physics_process(false)
	var field:=game.estate.outside
	var combat:=game.combat
	var near:=game.activities._spawn_wolf(game,5703,ground(0,-4),5,8)
	var far:=game.activities._spawn_wolf(game,5704,ground(0,-10),5,8)
	var hp:=near.health
	var flank:=game.activities._spawn_wolf(game,5705,ground(2.5,-6),5,8)
	key(KEY_F3)
	near.position=ground(0,7)
	key(KEY_TAB)
	var first:=combat.target
	assert(first!=near,"skip the off-screen creature")
	key(KEY_TAB)
	var second:=combat.target
	assert(first!=second and second!=near)
	near.position=ground(.8,-3.)
	first.position=ground(0.,-18.)
	second.position=ground(3.,-7.)
	combat.cycle(game,-1)
	assert(combat.target==first,"reverse during a crossing")
	combat.clear()
	near.position=ground(0,-4)
	far.position=ground(0,-10)
	flank.position=ground(16.,-4.)
	var wall:=StaticBody3D.new()
	var collision:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=Vector3(8.,5.,.25)
	collision.shape=box
	wall.add_child(collision)
	field.add_child(wall)
	wall.global_position=ground(0,-7)
	await frames(3)
	key(KEY_F3)
	point(ground(0,-5))
	key(KEY_R)
	var zone:=game._zone
	assert(zone and zone.heading.dot(Vector3.FORWARD)>.995)
	assert(zone.mesh.get_aabb().position.z > -7.3,"preview through wall")
	assert(zone.hit_count==1 and combat.zone_units(game,zone)==[near])
	assert(zone._marks.multimesh.visible_instance_count==1)
	var eye:=game.player.global_position+Vector3.UP*1.32
	var end:=Area.path_end(game,eye,zone.heading,zone.reach)
	assert(is_equal_approx(end.z,wall.global_position.z+.125))
	release(KEY_R)
	assert(near.health==hp-72 and far.health==hp)
	wall.queue_free()
	await frames(40)
	combat.tick(game,.7)
	# Crossing the edge while the cursor stays still must update the prompt.
	point(ground(0,-8))
	key(KEY_5)
	zone=game._zone
	assert(zone.hit_count==2 and zone._marks.multimesh.visible_instance_count==2)
	var pattern:=Game.Combat.describe(Game.Weapon.BOW,10,0,zone.origin,zone.point,zone.heading,false)
	assert(is_equal_approx(pattern.half_angle,zone.width))
	far.position=ground(5.,-10.)
	game._tick_combat(.016)
	assert(zone.hit_count==1 and "1 个目标" in game.hud.target_name.text)
	far.position=ground(3.2,-10.)
	game._tick_combat(.016)
	assert(zone.hit_count==2 and "2 个目标" in game.hud.target_name.text)
	var lanes:=pattern.fan_targets(zone.origin,combat.zone_units(game,zone))
	assert(lanes.size()==5 and lanes.count(null)==3 and lanes.has(near) and lanes.has(far))
	release(KEY_5)
	assert(far.health==hp-50 and near.health==hp-122)
	# Both endpoints change in height after release. Two wakes must follow
	# until contact, while the other three continue through the empty fan.
	near.position.y+=.76
	far.position.y-=.27
	await frames(25)
	var wakes:=field.get_children().filter(func(node):return node.has_node("FlightRibbon"))
	assert(wakes.size()==5)
	for recipient in [near,far]:
		var spot:=combat.aim_point(recipient)
		assert(wakes.filter(func(wake):return wake.global_position.distance_to(spot)<.04).size()==1)
	near.position.y-=.76
	far.position.y+=.27
	await frames(20)
	combat.tick(game,.75)
	key(KEY_F2)
	point(ground(.7,-8.))
	key(KEY_T)
	zone=game._zone
	assert(zone.hit_count==2 and zone.point.distance_to(ground(.7,-8.))<.36)
	var selected:=zone.point
	# Cancel without consuming a cooldown or leaving marker geometry behind.
	var cancel:=InputEventMouseButton.new()
	cancel.button_index=MOUSE_BUTTON_RIGHT
	cancel.position=zone.cursor
	cancel.pressed=true
	game._input(cancel)
	assert(not game._zone and zone.is_queued_for_deletion() and combat.remaining(12)==0.)
	assert(not field.has_node("FrostFlower"))
	key(KEY_T)
	assert(selected.is_equal_approx(game._zone.point))
	release(KEY_T)
	var ice:=field.get_node("FrostFlower") as MultiMeshInstance3D
	assert(not ice.visible and ice.multimesh.instance_count==18)
	assert(ice.global_position.distance_to(selected)<.01)
	await frames(24)
	assert(ice.visible and combat.target_health(far)==hp-133)
	for i in ice.multimesh.instance_count:
		var p:=ice.to_global(ice.multimesh.get_instance_transform(i).origin)
		assert(absf(p.y-Game.Combat.Fx.Frost.Ground.impact_point(game,p).y)<.025)
	await frames(120)
	assert(not is_instance_valid(ice))
	assert(not field.has_node("ProjectileWake") and not field.has_node("FlyingLight"))
	# Fork membership stays fixed, even if one endpoint dies and a third
	# creature enters the area between releasing the key and the pulse.
	combat.tick(game,3.)
	assert(not is_instance_valid(near) and is_instance_valid(far))
	near=game.activities._spawn_wolf(game,5706,ground(-1.,-8.),5,8)
	var lightning_damage:=roundi(62*Game.Armory.multiplier(game.inventory.hunter_level(),0))
	far.position=ground(1.,-8.)
	await frames(2)
	point(ground(.0,-8.))
	key(KEY_5)
	var center:=game._zone.point
	assert(game._zone.hit_count==2)
	var before:=near.health
	var late_hp:=flank.health
	release(KEY_5)
	var arc:=field.get_node("ChainLightning") as Game.Combat.Fx.Chain
	assert(arc.multimesh.instance_count==4 and arc._links.size()==2 and not arc.visible)
	assert(near.health==before-lightning_damage and combat.target_health(near)==before)
	assert(far.is_queued_for_deletion() and arc.global_position.distance_to(center)<.001)
	var path:=arc._links[0]
	if path._target.get_ref()!=near: path=arc._links[1]
	near.position=ground(-2.7,-7.9)
	flank.position=ground(.1,-8.)
	key(KEY_F3)
	await frames(17)
	assert(arc.visible and path.point.distance_to(combat.aim_point(near))<.001)
	assert(arc.global_position.distance_to(center)<.001 and combat.target_health(near)==before-lightning_damage)
	assert(game.combat_audio._cache.has(&"chain") and flank.health==late_hp)
	await frames(65)
	assert(not is_instance_valid(arc))
	# Score now, but let the shot arrive before the training plate tips over.
	var plate:=game.estate.targets[1] as Game.Estate.Target
	var ahead:=plate.global_position+Vector3.BACK*12.
	game._walk_to(game.estate.ground(Vector2(ahead.x,ahead.z))+Vector3.UP*.06)
	combat.tick(game,3.)
	key(KEY_F3)
	combat.target=plate
	var credits:=game.armory.credits()
	combat.cast(game,0,true)
	assert(game.armory.credits()>credits)
	await frames(12)
	assert(is_zero_approx(plate._plate.rotation.x))
	await frames(20)
	assert(plate._plate.rotation.x<-.15)
	await frames(60)
	assert(is_zero_approx(plate._plate.rotation.x) and not plate._shape.disabled)
	game.free()
	print("ESTATE_RANGED_OK blocked line, fan edge, stationary pointer, frost terrain, lightning forks, training plate")
	quit()
