extends SceneTree
const Session := preload("res://games/cultivation/cultivation_session.gd")
const W := preload("res://games/cultivation/cultivation_waterworks.gd")
const Mill := preload("res://games/cultivation/cultivation_waterworks_view.gd")
const Beast := preload("res://games/cultivation/cultivation_ridge_beast.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Progress := preload("res://games/cultivation/cultivation_progress.gd")
const Inventory := preload("res://scripts/lobby_inventory.gd")
var g: Session
var path: String
var failed:=false
var images:=""
var route: String
var live_cave:=false

func _initialize() -> void: run.call_deferred()

func verify(ok: bool,what: String) -> void:
	if not ok and not failed:
		failed=true
		push_error("WATERWORKS FAILED "+what)
		quit(1)

func settle() -> void:
	for i in 7: await physics_frame

func land(p: Vector2) -> void:
	g.journal.close_page()
	g.frontier_journey.water.observing=false
	g._ground_teleport(p,0)
	await settle()

func walk(goal: Vector2) -> bool:
	var budget:=ceili(g._location().distance_to(goal)*30)+100
	for i in budget:
		var at:=g._location()
		if at.distance_to(goal)<.17: return true
		var d:=at.direction_to(goal)
		g.player.velocity=Vector3(d.x*5.8,-3,d.y*5.8)
		g.player.move_and_slide()
		if live_cave and g.in_trial and not g.enemies.is_empty(): g.enemies[0].step(1.0/60,g,g.frontier_journey.water)
		await physics_frame
	print("WATER WALK BLOCK ",g.player.position," goal ",goal)
	return false

func open_at_terrace() -> void:
	var inn:=Mill.Room.Streets.INN
	await land(inn+Vector2(0,6))
	for off: Vector2 in [Vector2(0,.1),Vector2(-4.7,.1),Vector2(-4.7,-2.8),Vector2(4.1,-2.8),Vector2(4.35,1.4),Vector2(1.35,1.5),Vector2(1.35,6.3)]:
		verify(await walk(inn+off),"walk to terrace "+str(off))
		if failed: return
	verify(g.frontier_journey.action()=="view","view F")
	g._interact()

func photo(after: bool) -> void:
	if images.is_empty(): return
	g.frontier_journey.water.capture()
	for i in 5:
		RenderingServer.force_draw(false)
		await process_frame
	var file:=W.photo_path(g.progress.path,after)
	verify(FileAccess.file_exists(file),"optional photo "+str(after))
	if not failed:
		var shot:=Image.load_from_file(file)
		verify(shot.get_width()==840,"photo width")
		shot.save_png(images.path_join("花坞通水后.png" if after else "花坞修复前.png"))

func enter_door() -> void:
	verify(g.frontier_journey.action()=="door","front of stone door")
	g._interact()
	await settle()
	verify(g.active_realm==W.REALM and g.current_map.get_world_3d()!=g.landscape.get_world_3d(),"separate World3D")

func leave_cave() -> void:
	g.journal.close_page()
	g._teleport(Vector3(0,.1,6.4),0)
	g._interact()
	await settle()
	verify(not g.in_trial and g._location().distance_to(W.DOOR)<1,"return to waterfall")

func start_session() -> void:
	g=Session.new()
	g.profile_path=path
	g.character_data=Profile.read(path)
	g.map_loading_enabled=false
	root.add_child(g)
	g.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not g.initial_content_built: await g.initial_content_ready
	g.set_physics_process(false)

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	route=args[0] if not args.is_empty() else "walkway"
	if args.size()>1:
		images=args[1]
		DirAccess.make_dir_recursive_absolute(images)
	var battle:=route=="charge"
	path="user://water-check-%d/hero.json"%Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	verify(Profile.write(Profile.defaults(),path)==OK,"profile")
	await start_session()
	var p:=g.progress
	var w:=g.frontier_journey.water
	verify(p.water_stage==0 and not p.archive_open,"clean save")
	p.ridge_flags["walkway" if battle else "terrace"]=true
	p.learn("vine_pull")
	p.assign("vine_pull",6)
	g._commit()
	if battle:
		await land(W.DITCH+Vector2(0,1.1))
		verify(g.frontier_journey.action()=="ditch","flower ditch F")
		g._interact()
	else:
		await open_at_terrace()
		await photo(false)
	verify(p.water_stage==W.Stage.SLUICE,"either opening")
	g.journal.close_page()
	w.observing=false
	if battle:
		for point: Vector2 in [Vector2(315.1,-88),Vector2(315.5,-91.2),Vector2(335,-85),Vector2(359,-86),Vector2(377,-96),Vector2(374,-94),W.GATE+Vector2(-2.6,1)]:
			verify(await walk(point),"follow dry channel upstream "+str(point))
			if failed: return
	else:
		var inn:=Mill.Room.Streets.INN
		for off: Vector2 in [Vector2(1.35,1.5),Vector2(4.35,1.4),Vector2(4.1,-2.8),Vector2(-4.7,-2.8),Vector2(-4.7,.1),Vector2(0,.1),Vector2(0,6.0),Vector2(4,10)]:
			verify(await walk(inn+off),"descend inn stairs "+str(off))
			if failed: return
		for point: Vector2 in [Vector2(368,-101),Vector2(372,-95),W.GATE+Vector2(-2.6,1)]:
			verify(await walk(point),"walk to mill "+str(point))
			if failed: return
	var facility=g.landscape.frontier_view.water_nodes.millworks
	var first: float=facility.knot.global_position.y
	for level in [1,2,3,0,1,2]:
		g.cooldowns.clear()
		g._cast_slot(6)
		verify(p.water_gate==level and facility.channels[level if level<3 else 0].visible,"sluice diversion "+str(level))
	verify(facility.knot.global_position.y>first+.70 and p.water_stage==W.Stage.CAVE,"raising the gate")
	var saved:=Progress.new(p.path)
	verify(saved.water_stage==p.water_stage and saved.water_gate==2,"saved gate")
	if battle:
		await land(W.POND)
		g._update_water_state()
		verify(g._swimming and g._water_depth>1.5,"deep pond starts swim")
		var swim_goal:=W.POND+Vector2(5.2,0)
		for i in 120:
			var at:=g._location()
			if at.distance_to(swim_goal)<.17: break
			var dir:=at.direction_to(swim_goal)
			g.player.velocity=Vector3(dir.x*3,clampf((W.WATER-.50-g.player.position.y)*8,-3.,4.4),dir.y*3)
			g.player.move_and_slide()
			g._update_water_state()
			await physics_frame
		verify(g._location().distance_to(swim_goal)<.25,"swim across pool")
		for i in 210:
			if not g._swimming: break
			g.player.velocity=Vector3(3.2,clampf((W.WATER-.50-g.player.position.y)*8,-3.,4.4),0)
			g.player.move_and_slide()
			g._update_water_state()
			await physics_frame
		verify(not g._swimming,"come ashore")
	else:
		p.ridge_flags.lowered=true
		g._commit()
		var tower:=Mill.Atlas.Ridge.LADDER
		await land(tower+Vector2(0,8.6))
		verify(await walk(tower+Vector2(0,-1.8)),"climb to observe entrance")
		g._interact()
		var tip:=Vector3(W.DOOR.x,Mill.Atlas.height(W.DOOR)+3.52,W.DOOR.y)
		var hit:=g.landscape.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(g.camera.position,tip,1,[g.player.get_rid()]))
		verify(w.tower_view and (hit.is_empty() or hit.position.distance_to(tip)<1.8),"stone door visible from old tower "+str(hit))
		await land(Mill.Atlas.Ridge.BRIDGE_B)
		for q: Vector2 in [Vector2(860,-72),Vector2(855,-75)]:
			verify(await walk(q),"mountainside "+str(q))
	verify(await walk(W.DOOR+Vector2(0,1)),"walk to entrance")
	if failed: return
	await enter_door()
	if battle:
		var beast:=g.enemies[0] as Beast
		g._teleport(Vector3(1.25,.05,-1.52),0)
		await settle()
		for i in 230:
			beast.step(1.0/60,g,w)
			if beast.motion==Beast.Motion.RUSH:
				g.player.position.x=-2.7
			if p.archive_open: break
			await physics_frame
		verify(p.archive_open and p.archive_solution=="charge","beast collision")
	else:
		live_cave=true
		var hp:=g.health
		for q: Vector2 in [Vector2(-6,5.8),Vector2(-6,-.95),W.LEVER]:
			verify(await walk(q),"raised catwalk "+str(q))
			if failed: return
		live_cave=false
		verify(g.health==hp,"catwalk bypass takes no damage")
		if not images.is_empty():
			var camera:=Camera3D.new()
			g.current_map.add_child(camera)
			camera.position=Vector3(4.1,3.7,4.9)
			camera.look_at(Vector3(-2.7,1.8,-2.8))
			camera.make_current()
			for i in 3:
				RenderingServer.force_draw(false)
				await process_frame
			g.viewport.get_texture().get_image().save_png(images.path_join("松涛水工洞.png"))
			g.camera.make_current()
			camera.queue_free()
		verify(g.player.position.y>2.9 and g.frontier_journey.action()=="catch","rear lever")
		g._interact()
		verify(p.archive_open and p.archive_solution=="walkway","open by hand")
	if failed: return
	g._save_journey()
	g.queue_free()
	await process_frame
	await start_session()
	p=g.progress
	w=g.frontier_journey.water
	verify(not g.in_trial and g._location().distance_to(W.DOOR)<2.1 and p.archive_open,"restart from open door")
	await enter_door()
	verify(p.archive_open and g.enemies.is_empty(),"re-entry after opening")
	for q: Vector2 in [Vector2(1.0,1.0),Vector2(1,-3.2),W.SCROLL+Vector2(0,.7)]:
		verify(await walk(q),"walk through opened dam")
	verify(g.frontier_journey.action()=="plan","reach blueprint")
	g._interact()
	verify(p.water_stage==W.Stage.PLAN,"collect plan")
	await leave_cave()
	await land(W.WHEEL+Vector2(-2,2.1))
	g._interact()
	verify(p.water_stage==W.Stage.RESTORED,"turn in plan")
	facility=g.landscape.frontier_view.water_nodes.millworks
	var angle: float=facility.wheel.rotation.x
	await settle()
	verify(facility.channels[3].visible and absf(facility.wheel.rotation.x-angle)>.001,"rotating wheel and full flower channel")
	await land(W.RACK)
	verify(g.landscape.frontier_view.water_nodes.linen.paper.visible and not g.landscape.frontier_view.market_rooms.dye.drying_rack.visible,"relocated dyer")
	w.dye()
	verify(not Profile.Collection.owned(path,{}).has(W.HAT),"base hat required")
	verify(Profile.Collection.grant(path,Mill.Atlas.Ridge.HAT)==OK,"base hat")
	g._interact()
	w.dye()
	verify(Profile.Collection.owned(path,{}).has(W.HAT),"actual dye")
	if not battle:
		await open_at_terrace()
		await photo(true)
		g.journal.close_page()
	var outfit:=Profile.read(path)
	outfit.wardrobe={"hat":W.HAT}
	verify(Profile.write(outfit,path)==OK and Profile.read(path).wardrobe.hat==W.HAT,"persist shared outfit")
	var reread:=Progress.new(p.path)
	verify(reread.water_stage==W.Stage.RESTORED and reread.archive_open and reread.archive_solution==route,"reload finished quest")
	var hub:=Inventory.new()
	root.add_child(hub)
	hub.build(path,outfit.wardrobe,func(_id): return null)
	verify(hub.find_child("BagItem_"+W.HAT,true,false)!=null,"lobby wearable")
	hub.find_child("WaterworksNotes",true,false).pressed.emit()
	if not images.is_empty():
		verify(hub.find_child("WaterBefore",true,false)!=null and hub.find_child("WaterAfter",true,false)!=null,"lobby notes images")
		hub.find_child("OpenWaterBefore",true,false).pressed.emit()
		var full: TextureRect=hub.find_child("FullPhoto",true,false)
		verify(is_instance_valid(full) and full.texture.get_width()==840,"full size album")
	if not failed: print("HUAWU_WATER_OK ",route," stage=",reread.water_stage," photos=",not images.is_empty())
	hub.queue_free()
	g.queue_free()
	await process_frame
	var cosmetics:=Profile.Collection.directory(path)
	for file in DirAccess.get_files_at(cosmetics): DirAccess.remove_absolute(cosmetics.path_join(file))
	DirAccess.remove_absolute(cosmetics)
	for file in DirAccess.get_files_at(path.get_base_dir()): DirAccess.remove_absolute(path.get_base_dir().path_join(file))
	DirAccess.remove_absolute(path.get_base_dir())
	# The audio mixer drains its waterfall playback queue on a separate real-time clock.
	for i in 20:
		OS.delay_msec(10)
		await process_frame
	quit(int(failed))
