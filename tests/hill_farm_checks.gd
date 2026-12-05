extends SceneTree
const FarmScene := preload("res://games/cultivation/hill_farm/game.tscn")
const Session := preload("res://games/cultivation/hill_farm/farm_session.gd")
const Hill := Session.Hill
const OldWorld := preload("res://games/cultivation/cultivation_frontier.gd")
var game: Session
var profile_path: String
func _initialize() -> void: run.call_deferred()

func move_to(p: Vector2) -> void:
	game.player.position=game.map.at(p,.12)
	game.player.velocity=Vector3.ZERO

func press(code: Key) -> void:
	var event:=InputEventKey.new()
	event.keycode=code
	event.physical_keycode=code
	event.pressed=true
	game._input(event)

func enter_realm(index: int) -> void:
	move_to(Hill.SHRINES[index])
	game.interact()
	while game._changing: await process_frame
	assert(game.realm==index and game.home.get_parent()==null)
	assert(game.player.get_parent()==game.map and game.home!=game.map)

func return_home() -> void:
	move_to(Hill.RETURN)
	game.interact()
	while game._changing: await process_frame
	assert(game.realm==-1 and game.home==game.map and game.camera.current)

func boot() -> void:
	game=FarmScene.instantiate()
	game.character_data=MorphAvatar.defaults()
	game.profile_path=profile_path
	root.add_child(game)
	while not game.initial_content_built: await process_frame
	for i in 24: await physics_frame
	assert(game.player.is_on_floor())
	game.set_physics_process(false)

func run() -> void:
	profile_path="user://hill-test-%d.json" % OS.get_process_id()
	assert(ProjectSettings.get_setting("application/config/name")=="小妹宇宙")
	assert(is_equal_approx(OldWorld.BOUNDS.get_area(),20*Hill.SIZE.x*Hill.SIZE.y))
	check_migration()
	await boot()
	assert(game.home.gate_nodes.size()==4 and game.farm.weapon=="staff")
	check_battlefield()
	assert(game.home.gate_alert_mask==0 and game.wave_caption.text=="距怪物来袭")
	assert(game.hud.objective.text.contains("首座防御设施") and game.hud.slots.size()==6)
	assert(game.hud.next_event.text.contains("灵谷成熟"))
	assert(game.hud.slots.pulse._badge.text=="未习" and game.hud.slots.staff._badge.text=="持用")
	var help:=game.hud.find_child("HelpButton",true,false) as Button
	assert(is_equal_approx(help.size.x,game.chart.size.x))
	assert(not help.get_global_rect().intersects(game.hud.slots.stars.get_global_rect()))
	press(KEY_F1)
	var before_help:=game.farm.clock
	game._physics_process(5)
	assert(game.field_guide.visible and not game.hud.visible and game.farm.clock==before_help)
	press(KEY_ESCAPE)
	assert(not game.field_guide.visible and game.hud.visible and not game.menu.visible)
	press(KEY_M)
	assert(game.chart.expanded)
	press(KEY_M)
	press(KEY_2)
	assert(game.farm.weapon=="bow" and game.held.get_node("WeaponModel").mesh!=null)
	var bow_holder := game.held
	for obsolete in ["saber","spear","flying","talisman","tide","sword",""]:
		game.equip(obsolete)
		assert(game.farm.weapon=="bow" and game.held==bow_holder)
	var distant:=game.combat.spawn(game.home,0,Hill.SPAWN+Vector2(0,-16),18)
	game.yaw=0
	game.fire()
	assert(game.character.motion.combat.kind=="bow_release" and distant.hp==18)
	assert(game.combat.shots.size()==1 and not game.combat.shots[0].splash)
	for j in 20: game.combat.tick_shots(.04)
	assert(distant.is_queued_for_deletion())
	game.cooldown=0
	press(KEY_1)
	assert(not is_instance_valid(bow_holder) and game.character.motion.combat.kind.is_empty())
	var a:=game.combat.spawn(game.home,0,Hill.SPAWN+Vector2(0,-4),22)
	var b:=game.combat.spawn(game.home,1,Hill.SPAWN+Vector2(.9,-4),22)
	game.yaw=0
	game.fire()
	assert(game.combat.shots.size()==1 and game.character.motion.combat.kind=="lantern")
	for j in 16: game.combat.tick_shots(.04)
	assert(a.is_queued_for_deletion() and b.is_queued_for_deletion() and game.foes.is_empty())
	game.cooldown=0
	for p: Vector2 in Hill.GATES: assert(game.map.ground(p)<game.map.ground(Vector2.ZERO)-15)
	move_to(Hill.PLOTS[0])
	game.interact()
	assert(game.farm.crop_stage(0)==1)
	game.tick(29)
	game.interact()
	assert(game.farm.grain==9 and game.farm.harvests==1)
	await enter_realm(0)
	var paused_clock := game.farm.clock
	game.tick(3.5)
	game._refresh()
	assert(game.farm.clock==paused_clock and game.wave_caption.text=="怪潮计时暂停" and game.home.gate_alert_mask==0)
	await return_home()
	for kind in 2:
		await enter_realm(kind)
		move_to(Hill.RELICS[0])
		var balance := game.farm.stones if kind==1 else game.farm.grain
		game.interact()
		assert((game.farm.stones if kind==1 else game.farm.grain)==balance+game.Farm.SUPPLY_AMOUNT[kind])
		await return_home()
		await enter_realm(kind)
		assert(not game.map.relics[0].visible)
		for i in range(1,3):
			move_to(Hill.RELICS[i])
			game.interact()
		game.persist()
		game.free()
		await boot()
		assert(game.realm==kind and game.farm.supply_masks[kind]==7 and not game.home.is_inside_tree())
		assert(not game.foes.is_empty())
		await return_home()
		game.selected=kind
		move_to(Hill.PADS[kind])
		game.interact()
		assert(game.home.buildings[kind]!=null and game.farm.pads[kind]==game.KIT[kind])
	move_to(Hill.PADS[4])
	assert(game.nearby().x!=1 and not game.farm.build(4,"tower"))
	press(KEY_K)
	assert(game.command.visible and game.planning.study.mend.disabled and not game.planning.study.pulse.disabled)
	game.planning.study.pulse.pressed.emit()
	assert(game.farm.stones==0 and game.farm.skills.has("pulse") and game.planning.study.pulse.disabled)
	assert(not game.hud.slots.pulse._badge.visible)
	game.learn_skill("pulse")
	press(KEY_ESCAPE)
	assert(not game.command.visible and not game.menu.visible)
	move_to(Hill.SPAWN)
	var dummy:=game.combat.spawn(game.home,0,Hill.SPAWN+Vector2.RIGHT*3,44)
	press(KEY_E)
	assert(dummy.is_queued_for_deletion() and game.farm.skills.pulse>0)
	assert(game.hud.slots.pulse._cooldown.visible)
	game.equip("bow")
	game.tick(game.farm.clock-15.1)
	game._refresh()
	assert(game.wave_value.text=="00:16" and game.home.gate_alert_mask==0)
	game.tick(.2)
	game._refresh()
	assert(game.wave_value.text=="00:15" and game.home.gate_alert_mask==15)
	for surface in game.home.gate_surfaces: assert(surface.get_shader_parameter("alert")==1.0)
	game.tick(game.farm.clock+.1)
	assert(game.farm.active and game.farm.wave==1)
	for i in 4: game.tick(1.2)
	assert(game.foes.size()==4)
	var lanes: Array=[]
	for mob in game.foes: lanes.append(mob.gate)
	lanes.sort()
	assert(lanes==[0,1,2,3] and not game.combat.soldiers.is_empty())
	game.persist()
	var save_path:=game.farm.path
	game.free()
	await boot()
	assert(game.farm.active and game.foes.size()==4 and game.farm.weapon=="bow" and not game.combat.soldiers.is_empty())
	assert(game.wave_value.text=="余敌 4" and game.home.gate_alert_mask==15)
	assert(game.hud.objective.text.contains("守住阵心"))
	assert(game.farm.pads.count("tower")==1 and game.farm.pads.count("factory")==1)
	game.equip("staff")
	for i in 2800:
		if not game.farm.active: break
		game.tick(.05)
	assert(not game.farm.active and game.farm.core>0,"Installed defenses must hold the first wave")
	game._refresh()
	assert(game.home.gate_alert_mask==0 and game.wave_value.text=="01:12")
	assert(game.farm.stones==8 and game.farm.supply_masks==[0,0])
	press(KEY_K)
	assert(not game.planning.expand_button.disabled)
	game.planning.expand_button.pressed.emit()
	assert(game.farm.tier==2 and game.home.buildings.size()==6 and game.farm.core_capacity()==210)
	assert(game.farm.stones==2 and game.farm.grain==4 and game.planning.expand_button.disabled)
	press(KEY_K)
	# Exercise the outermost plots, factory production and both remaining spells.
	game.farm.grain=32
	game.farm.stones=42
	game.farm.core=130
	press(KEY_K)
	game.planning.expand_button.pressed.emit()
	game.planning.study.mend.pressed.emit()
	game.planning.study.stars.pressed.emit()
	press(KEY_K)
	assert(game.farm.tier==3 and game.home.buildings.size()==8 and not game.farm.expand_sect())
	assert(game.farm.core==190)
	press(KEY_R)
	assert(game.farm.core==225)
	press(KEY_R)
	assert(game.farm.core==225)
	for i in 4: game.combat.spawn(game.home,0,Hill.SPAWN+Vector2(i+1,0),50)
	press(KEY_3)
	assert(game.foes.size()==1 and game.farm.skills.stars>0)
	game.combat.damage(game.foes[0],99)
	move_to(Hill.PADS[7])
	game.selected=1
	game.interact()
	assert(game.farm.pads[7]=="factory")
	game.persist()
	game.free()
	await boot()
	assert(game.home.buildings.size()==8 and game.home.buildings[7]!=null and game.farm.stones==5)
	assert(game.farm.skills.stars>0 and game.farm.skills.size()==3 and game.farm.core==225)
	game.start_wave()
	game.combat.defenses(.2,game.map,game.farm)
	assert(game.combat.soldiers.any(func(guard): return guard.station==7))
	# Remove each beast as it spawns. A lane stays red until its final queued spawn.
	var total := game.wave_size()
	for index in total-1:
		game.tick(1.2)
		assert(game.foes.size()==1 and game.foes[0].gate==game.spawn_lane(index))
		game.combat.damage(game.foes[0],999)
	game._refresh()
	assert(game.home.gate_alert_mask==8 and game.home.gate_surfaces[0].get_shader_parameter("alert")==0.0)
	game.tick(1.2)
	game._refresh()
	assert(game.farm.pending==0 and game.home.gate_alert_mask==8)
	game.farm.core=1
	game.combat.spawn(game.map,0,Vector2.ZERO,200)
	game.tick(.1)
	assert(game.farm.core==0)
	game._refresh()
	assert(game.home.gate_alert_mask==0 and game.wave_value.text=="待重整")
	move_to(Vector2.ZERO)
	game.interact()
	assert(game.farm.core==game.farm.core_capacity() and not game.farm.active)
	await check_barricade()
	game.free()
	# Let the audio mixer release stopped cues after the accelerated wave simulation.
	var drain_until:=Time.get_ticks_msec()+120
	while Time.get_ticks_msec()<drain_until: await process_frame
	DirAccess.remove_absolute(save_path)
	print("HILL_FARM_PLAY_OK terrain, four winding routes, durable barricades, HUD, weapons, expansion and saves")
	quit()

func check_battlefield() -> void:
	for lane in Hill.GATES.size():
		var gate: Vector2=Hill.GATES[lane]
		assert(gate.length()>=130.0 and game.home.gate_nodes[lane].position.is_equal_approx(game.home.at(gate)))
		var first:=Hill.trail(lane,Hill.BATTLE_RADII[0])
		var second:=Hill.trail(lane,Hill.BATTLE_RADII[1])
		assert(first.distance_to(second)>40.0 and gate.distance_to(second)>19.0)
		var across:=gate.normalized().orthogonal()*13
		for center in [first,second]:
			assert(absf(game.home.at(center+across).y-game.home.at(center-across).y)<4)
			var floor_y:=game.home.at(center).y
			var ray:=PhysicsRayQueryParameters3D.create(Vector3(center.x,floor_y+2,center.y),Vector3(center.x,floor_y-2,center.y))
			var hit:=game.home.get_world_3d().direct_space_state.intersect_ray(ray)
			assert(not hit.is_empty() and absf(hit.position.y-floor_y)<.025)
		var prior:=game.home.at(Vector2.ZERO)
		var length:=0.0
		for radius in range(2,roundi(gate.length())+1,2):
			var point:=game.home.at(Hill.trail(lane,float(radius)))
			assert(absf(point.y-prior.y)<.65*Vector2(point.x-prior.x,point.z-prior.z).length(),"The approach to every gate must stay walkable")
			length+=point.distance_to(prior)
			prior=point
		assert(length>gate.length()*1.24)
		var pass_center:=Hill.pass_point(lane)
		var width:=Hill.trail_forward(lane,Hill.PASS_RADIUS).orthogonal()*17
		assert(game.home.at(pass_center+width).y>game.home.at(pass_center).y+7)
		assert(game.home.at(pass_center-width).y>game.home.at(pass_center).y+7)
	assert(game.home.at(Vector2(109,-94)).y>game.home.at(Vector2.ZERO).y+40)

func check_barricade() -> void:
	var lane:=2
	var pass_center:=Hill.pass_point(lane)
	move_to(pass_center-Hill.trail_forward(lane,Hill.PASS_RADIUS)*2)
	game.farm.grain=9
	game.farm.stones=4
	game.interact()
	assert(game.farm.grain==5 and game.farm.stones==2 and game.farm.barricades[lane]==Session.Farm.BARRICADE_MAX)
	assert(is_instance_valid(game.home.barricades[lane]))
	game.start_wave()
	game.farm.pending=0
	var beast:=game.combat.spawn(game.home,lane,Hill.trail(lane,Hill.PASS_RADIUS+4),500)
	for i in 80: game.tick(.05)
	assert(Vector2(beast.position.x,beast.position.z).distance_to(pass_center)<7)
	assert(game.farm.barricades[lane]>0 and game.farm.barricades[lane]<Session.Farm.BARRICADE_MAX)
	var before_repair: int=game.farm.barricades[lane]
	game.interact()
	assert(game.farm.grain==3 and game.farm.barricades[lane]>before_repair)
	game.persist()
	game.free()
	await boot()
	assert(game.farm.barricades[lane]>0 and is_instance_valid(game.home.barricades[lane]))
	assert(game.foes.size()==1 and game.foes[0].next_trail_step==roundi(Hill.PASS_RADIUS/Hill.TRAIL_STEP))
	for i in 540: game.tick(.05)
	game._refresh()
	assert(game.farm.barricades[lane]==0 and game.home.barricades[lane]==null)
	assert(game.foes[0].next_trail_step<roundi(Hill.PASS_RADIUS/Hill.TRAIL_STEP))

func check_migration() -> void:
	var path := profile_path.get_basename()+"-legacy.json"
	var file := path.get_basename()+".hill-farm.json"
	var old := {"format":"hill-farm-1","weapon":"saber","grain":11,"kits":{"tower":2,"factory":1},"pads":["factory","","","tower"],
		"expedition":{"kind":1,"mask":3,"hp":64,"x":4,"z":1}}
	assert(Session.Farm.Profile.write_record(old,file)==OK)
	var migrated := Session.Farm.new(path)
	assert(migrated.weapon=="staff" and migrated.grain==11 and migrated.stones==21 and migrated.supply_masks==[0,3])
	assert(migrated.pads[0]=="factory" and migrated.pads[3]=="tower" and migrated.expedition.hp==64)
	assert(migrated.save()==OK)
	assert(Session.Farm.new(path).stones==21)
	DirAccess.remove_absolute(file)
