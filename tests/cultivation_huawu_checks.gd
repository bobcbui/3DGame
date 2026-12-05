extends SceneTree
const Session := preload("res://games/cultivation/cultivation_session.gd")
const Data := preload("res://games/cultivation/cultivation_data.gd")
const Progress := preload("res://games/cultivation/cultivation_progress.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Way := Data.Frontier.Huawu
var g: Session
var path: String
var pictures := ""

func _initialize():
	_run.call_deferred()

func settle():
	for i in 18: await physics_frame

func land(at: Vector2):
	g.journal.close_page()
	g._ground_teleport(at,0)
	await settle()

func choose(text: String):
	var options := g.journal.page_content.find_child("DialogueActions",true,false)
	assert(options!=null,text)
	for b: Button in options.find_children("*","Button",true,false):
		if b.text.contains(text):
			b.pressed.emit()
			return
	assert(false,"Missing choice "+text)

func floor_y(at: Vector2) -> float:
	var ray:=PhysicsRayQueryParameters3D.create(Vector3(at.x,18,at.y),Vector3(at.x,-7,at.y),1,[g.player.get_rid()])
	var hit:=g.landscape.get_world_3d().direct_space_state.intersect_ray(ray)
	return hit.position.y if not hit.is_empty() else -INF

func photo(id: String, eye: Vector3, target: Vector3):
	if pictures.is_empty(): return
	var cam:=Camera3D.new()
	g.landscape.add_child(cam)
	cam.position=eye
	cam.look_at(target)
	cam.make_current()
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	assert(g.viewport.get_texture().get_image().save_png(pictures.path_join(id+".png"))==OK)
	g.camera.make_current()
	cam.queue_free()

func _run():
	if not OS.get_cmdline_user_args().is_empty():
		pictures=OS.get_cmdline_user_args()[0]
		DirAccess.make_dir_recursive_absolute(pictures)
	g=Session.new()
	g.profile_path=""
	g.character_data=Profile.defaults()
	root.add_child(g)
	g.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not g.initial_content_built: await g.initial_content_ready
	g.map_loading_enabled=false
	path="user://huawu-test-%d.json"%Time.get_ticks_usec()
	g.progress.path=path
	await land(Way.NOTICE)
	assert(g._prompt().contains("修桥告示"))
	g._interact()
	choose("接下")
	assert(g.progress.huawu_stage==Way.Stage.CART)
	g.frontier_journey.toggle_tracking()
	assert(not g.progress.huawu_tracked and not g._destination().is_finite())
	await land(Way.WEST)
	assert(floor_y(Way.CROSSING)<-2 and floor_y(Way.FORD)>6)
	await photo("东溪断桥",Vector3(Way.WEST.x-6,15,Way.WEST.y+10),Vector3(Way.CROSSING.x,7,Way.CROSSING.y))
	await land(Way.CART)
	g._interact()
	assert(g.progress.huawu_stage==Way.Stage.LEDGER)
	await land(Way.LEDGER)
	g._interact()
	assert(g.progress.huawu_stage==Way.Stage.NAILS and Progress.new(path).huawu_stage==Way.Stage.NAILS)
	var cave:=Data.Frontier.by_id(Way.CAVE)
	await land(cave.point)
	g._interact()
	assert(g.in_trial and g.active_realm==Way.CAVE)
	for enemy in g.enemies.duplicate(): g._hit(enemy,9999)
	assert(g.progress.huawu_stage==Way.Stage.REPAIR and g.progress.count("bridge_nails")==1)
	assert(not g.frontier_journey.cleared(Way.CAVE))
	g._leave_trial()
	await land(Way.EAST)
	g._interact()
	assert(Progress.new(path).huawu_stage==Way.Stage.OPEN and g.progress.count("bridge_nails")==0)
	g.journal.close_page()
	await settle()
	assert(absf(floor_y(Way.CROSSING)-8.10)<.08)
	await photo("花溪通车",Vector3(Way.WEST.x-4,12,Way.WEST.y+5.8),Vector3(Way.CROSSING.x-3,8.7,Way.CROSSING.y))
	await land(Way.WEST)
	g.set_physics_process(false)
	for i in 620:
		if g._location().x>Way.EAST.x:
			break
		g.player.velocity=Vector3(4.8,-1.5,0)
		g.player.move_and_slide()
		await physics_frame
	g.set_physics_process(true)
	assert(g._location().x>Way.EAST.x and g.player.is_on_floor(),"Bridge walk stopped at %s on_floor=%s floor=%s" % [g.player.position,g.player.is_on_floor(),floor_y(g._location())])
	for flower: Vector2 in Way.FLOWERS:
		await land(flower)
		g._interact()
		g._interact()
	assert(g.progress.count(Way.PETAL)==3 and Progress.new(path).frontier_gathered.size()==3)
	await land(Way.DYE+Vector2(1.25,1.35))
	g._interact()
	choose("染袍")
	assert(g.progress.wardrobe_outfit().robe==Way.ROBE and g.progress.count(Way.PETAL)==0)
	assert(Progress.new(path).wardrobe_outfit().robe==Way.ROBE)
	var costume:=g.wardrobe_view.views.robe as MeshInstance3D
	assert(costume.mesh!=null and costume.get_surface_override_material(0).get_shader_parameter("dye")==Color("e9969a"))
	await land(Way.ORE)
	g._interact()
	assert(g.progress.count(Way.METAL)==3)
	if g.progress.count("blade")==0: g.progress.adjust("blade",1)
	g.progress.weapon_slots[0]="blade"
	g.progress.active_weapon_slot=0
	await land(Way.ANVIL)
	g._interact()
	choose("淬炼")
	assert(g.progress.weapon_upgrades.blade==1 and g.progress.count(Way.METAL)==1)
	await land(Way.DOCK_A)
	g.frontier_journey.weather=3
	g._interact()
	choose("等雨歇")
	choose("乘夜船")
	assert(g.frontier_journey.sailing and g._capture_journey().point==Way.DOCK_A)
	for i in 370: await physics_frame
	assert(not g.frontier_journey.sailing and g._location().distance_to(Way.DOCK_B)<2.5)
	await land(Way.WEST)
	assert(g.camera.environment!=g.frontier_journey.night_sky or g.frontier_journey.night_sky==null)
	assert(is_instance_valid(g.landscape.frontier_view.freight.driver) and absf(floor_y(Way.CROSSING)-8.10)<.08)
	g.progress.xp=800
	g.progress.learn("mountain_quake")
	await land(Data.Frontier.by_id(Way.VILLAGE).camp)
	var wolf:=g.enemies[0]
	assert(wolf.species=="wolf" and wolf.level==6 and wolf.rite_kind=="")
	wolf.windup=.45
	var hp:=wolf.health
	g._hit(wolf,10,"mountain_quake")
	assert(wolf.windup==0 and hp-wolf.health==14)
	g.progress.xp=0
	var hard:=Data.Frontier.by_id("frontier_88")
	var boundary: Vector2=hard.point-Vector2(Data.Frontier.CELL.x*.5+12,0)
	await land(boundary)
	g.frontier_journey._scan_danger(boundary)
	assert(g.progress.danger_seen.has(hard.id))
	await land(hard.point)
	var demo:=g.landscape.frontier_view.find_child("GatePrimer",true,false)
	assert(demo!=null)
	g._interact()
	var boss:=g.realm_guardian
	assert(boss.followup_rite==Way.extra_rite(hard.skin))
	var kinds:Array[String]=[]
	boss.rite_started.connect(func(): kinds.append(boss._casting_kind))
	boss.recovery=0
	boss.windup=0
	boss.rite_left=0
	var target:=boss.position+Vector3(0,0,1)
	boss.tick(.01,target)
	boss.tick(boss.windup+.01,target)
	boss.tick(boss.rite_afterglow+.02,target)
	assert(kinds==[hard.skin,boss.followup_rite] and boss.windup>0)
	boss.interrupt_attack()
	assert(boss.rite_phase==0)
	g.progress.path=""
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("HUA_WU_OK bridge walk/ferry/dye/forge/danger/two-stage guardian/returning wolf")
	g.free()
	await process_frame
	quit()
