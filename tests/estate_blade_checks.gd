extends "res://tests/estate_sandbox_checks.gd"
## Exercise real input, animations, contact cues and hit tests together.
const Trail := preload("res://games/princess/estate_blade_trail.gd")
const CENTER := Vector2(-62,-590)
const OFFSETS := [Vector2(0.,-2.1),Vector2(1.5,-1.6),Vector2(2.,-.2),Vector2(0.,2.)]
var targets:Array[Game.Wildling]=[]

func frames(n:int) -> void:
	for i in n: await physics_frame

func active_trail() -> Trail:
	for node in game.player.get_parent().get_children():
		if node is Trail and not node.is_queued_for_deletion(): return node
	return null

func run() -> void:
	assert(Game.Profile.write(Game.Profile.defaults(),file)==OK)
	assert(Game.Inventory.new(file).set_preference(Game.WorldSeed.KEY,2013534544))
	await start()
	game._walk_to(game.estate.ground(CENTER)+Vector3.UP*.08)
	await frames(18)
	assert(is_equal_approx(game._shoulder_offset,.55))
	game._show("options")
	var sliders:=game.hud._page_body.find_children("*","HSlider",false,false)
	assert(sliders.size()==3)
	var slider:=sliders[2] as HSlider
	assert(is_equal_approx(slider.value,.55))
	slider.value=-.8
	assert(is_equal_approx(game._shoulder_offset,-.8))
	slider.value=1.35
	assert(is_equal_approx(game._shoulder_offset,1.35))
	game._show("")
	assert(is_equal_approx(float(Game.Inventory.new(file).preference("shoulder",0.)),1.35))
	await frames(48)
	var camera:=game.camera.global_transform
	for i in OFFSETS.size():
		var at:=game.estate.ground(CENTER+OFFSETS[i])
		var wolf:=game.activities._spawn_wolf(game,8231+i,at,5,8)
		targets.append(wolf)
	game._refresh()
	var nearby:=game.hud.mini._wildlife.size()
	assert(nearby>=targets.size())
	var hero:=game.combat
	hero.target=targets[0]
	var health:=targets[0].health
	var initial:=targets[0].global_position
	tap_skill(KEY_E)
	for i in 3:
		if i>0:
			for tick in 38:
				if hero.blade_step==i+1: break
				await physics_frame
		var kind:String=Game.Combat.SWORD_CHAIN[i]
		assert(hero.automatic and hero.blade_step==i+1 and game.character.motion.combat.kind==kind)
		assert(targets[0].health==health-34*(i+1))
		assert(targets[1].health==health-(34 if i==2 else 0))
		assert(targets[2].health==health and targets[3].health==health)
		var contact:float=Game.Combat.Fx.Pose.DURATIONS[kind]*Game.Combat.Fx.Pose.CONTACT
		await frames(floori(contact*60.)-1)
		assert(hero.target_health(targets[0])==health-34*i)
		assert(game.hud._blade_step==i+1)
		assert(game.combat_audio._cache.has([&"sword",&"rising_slash",&"finishing_slash"][i]))
		var trail:=active_trail()
		assert(trail and trail.mesh.get_surface_count()==1 and trail._samples.size()>=2)
		var grip:=game.character.skeleton.get_bone_global_pose(game.character.motion.limbs[1].hand)
		var blade:=game.character.skeleton.global_transform*grip*game.weapon_view.transform
		var current:=trail.global_transform*trail._samples[-1]
		assert(current.is_equal_approx(blade))
		await frames(4)
		assert(hero.target_health(targets[0])==targets[0].health)
		assert(targets[0]._reaction and targets[0].global_position.is_equal_approx(initial))
		assert(game.camera.global_position.distance_to(camera.origin)<.005)
		print("SWORD ",kind," real hit ",targets[0].health," adjacent ",targets[1].health)
	tap_skill(KEY_E)
	assert(not hero.automatic)
	await frames(69)
	assert(hero.blade_step==0 and game.hud._blade_step==0 and not active_trail())
	tap_skill(KEY_E)
	assert(hero.blade_step==1)
	await frames(7)
	key(KEY_Z)
	assert(hero.blade_step==0 and game.holstered)
	await frames(24)
	assert(not active_trail())
	key(KEY_Z)
	for i in targets.size(): game.activities._remove_wolf(game,8231+i)
	await frames(16)
	assert(game.hud.mini._wildlife.size()==nearby-targets.size())
	# No selection or hit is needed to play all three attacks.
	for i in 3:
		tap_skill(KEY_E)
		assert(not hero.automatic and hero.target==null and hero.blade_step==i+1)
		await frames(35)
	key(KEY_F2)
	assert(hero.blade_step==0 and hero.equipped==Game.Weapon.STAFF,
		"F2 equip=%s chain=%d focus=%s locked=%s page=%s"%[hero.equipped,hero.blade_step,game._focused,game._locked,game._page])
	await frames(28)
	assert(not active_trail())
	# The first kill levels up the player midway through one radial attack.
	game.activities.encounter=Game.Inventory.make_id()
	assert(game.inventory.set_preference("hunter_xp",15))
	key(KEY_F1)
	await frames(23)
	var first:=game.activities._spawn_wolf(game,8241,game.estate.ground(CENTER+OFFSETS[1]),5,8)
	var other:=game.activities._spawn_wolf(game,8242,game.estate.ground(CENTER+OFFSETS[0]),5,8)
	first.health=5
	hero.target=first
	game._refresh()
	await frames(3)
	var label:=game.hud.target_name.text
	var growth:=game.hud.growth.text
	var before_note:=game.hud.notice.text
	var visual:=first.visual
	var toward:=first.global_position-game.player.global_position
	var direction:=atan2(toward.x,toward.z)
	var yaw:=game.yaw
	key(KEY_4)
	assert(game._zone and game._zone.hit_count==2)
	var release:=InputEventKey.new()
	release.physical_keycode=KEY_4
	game._input(release)
	assert(not game._zone and absf(angle_difference(hero._turn_to,direction))<.001)
	assert(game.inventory.hunter_level()==2 and other.health==other.maximum-95)
	assert(not hero.target and game.activities.awaiting_contact())
	game._refresh()
	await frames(6)
	assert(game.hud.growth.text==growth and game.hud.notice.text==before_note)
	assert(game.hud.target_name.text==label and not label.is_empty() and game.target_ring.visible)
	assert(not visual.has_meta("finished") and not game.estate.outside.has_node("BladeImpact"))
	await frames(7)
	assert(not game.activities.awaiting_contact() and visual.has_meta("finished"))
	assert(absf(angle_difference(direction,game.character.rotation.y))<.001 and game.yaw==yaw)
	assert(game.hud.growth.text.begins_with("Lv.2") and "战利品" in game.hud.notice.text)
	assert(not game.target_ring.visible and game.hud.target_name.text.is_empty())
	var effect:=game.estate.outside.get_node("BladeImpact") as Game.Combat.Fx.BladeImpact
	assert(effect and effect.mesh.get_surface_count()==1 and effect._age<.12)
	await frames(11)
	hero.target=other
	hero.cast(game,0,true)
	assert(other.health==other.maximum-95-35)
	game.activities._remove_wolf(game,8242)
	await frames(23)
	game._auto_run=true
	await frames(47)
	assert(game.combat_audio._cache.has(&"grass"))
	assert(not is_instance_valid(effect) and not is_instance_valid(visual))
	var planted:=game.combat_audio._last_frame[&"grass"]
	game.jump_buffer=.16
	await frames(10)
	assert(not game.player.is_on_floor())
	for i in 50:
		assert(game.combat_audio._last_frame[&"grass"]==planted)
		if game.player.is_on_floor(): break
		await physics_frame
	assert(game.player.is_on_floor())
	key(KEY_V)
	planted=game.combat_audio._last_frame[&"grass"]
	await frames(9)
	assert(game.combat.evasive and game.combat_audio._last_frame[&"grass"]==planted)
	game.free()
	print("ESTATE_BLADE_OK")
	quit()
