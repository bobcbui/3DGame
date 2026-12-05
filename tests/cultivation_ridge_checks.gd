extends SceneTree
const Game := preload("res://games/cultivation/cultivation_session.gd")
const Atlas := preload("res://games/cultivation/cultivation_frontier.gd")
const Ridge := Atlas.Ridge
const View := preload("res://games/cultivation/cultivation_ridge_view.gd")
const Beast := preload("res://games/cultivation/cultivation_ridge_beast.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Closet := preload("res://scripts/cosmetic_collection.gd")
const Progress := preload("res://games/cultivation/cultivation_progress.gd")
const Way := Atlas.Huawu
var g: Game
var shots:=""
var save_base: String
var live_beasts:=false
var ticks:=0
var failed := false

func _initialize() -> void: run.call_deferred()

func ensure(test: bool, note: String) -> void:
	if not test and not failed:
		failed=true
		push_error("PINE CHECK FAILED "+note)
		quit(1)

func settle() -> void:
	for i in 12: await physics_frame

func walk(to: Vector2, speed:=6.5) -> bool:
	g.journal.close_page()
	var frames:=ceili(g._location().distance_to(to)*60/speed)*2+100
	for i in frames:
		var h:=g._location()
		if h.distance_to(to)<.19: return true
		var d:=h.direction_to(to)
		g.player.velocity=Vector3(d.x*speed,-3.0,d.y*speed)
		g.player.move_and_slide()
		g.character.rotation.y=atan2(d.x,d.y)
		ticks+=1
		if live_beasts: g.frontier_journey.ridge.tick(1.0/60)
		if ticks%12==0:
			g.landscape.frontier_view.follow(g._location())
			g.frontier_journey.ridge.discover(g._location())
		await physics_frame
	print("WALK_STOP ",g.player.position," -> ",to)
	if g._location().distance_to(View.Room.Streets.INN)<10:
		var inn=g.landscape.frontier_view.market_rooms.inn
		print("BALCONY flags ",g.progress.ridge_flags," height ",inn.global_position," door ",inn.balcony_gate_shape.disabled)
		for h: float in [.02,.16,.48,.9,1.4,1.9]:
			var a:=g.player.position+Vector3.UP*h
			var hit:=g.landscape.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,a+Vector3.BACK*1.5,1,[g.player.get_rid()]))
			if hit.has("collider"):
				var body: CollisionObject3D=hit.collider
				var part=body.shape_owner_get_owner(body.shape_find_owner(hit.shape))
				print("COLLISION ",h," ",part.get_path()," ",part.position)
	for j in g.player.get_slide_collision_count():
		var hit:=g.player.get_slide_collision(j)
		print("blocked by ",hit.get_collider().get_path()," normal ",hit.get_normal())
	return false

func shot(title: String, eye: Vector3,target: Vector3) -> void:
	if shots.is_empty(): return
	var cam:=Camera3D.new()
	g.landscape.add_child(cam)
	cam.global_position=eye
	cam.look_at(target)
	cam.fov=63
	cam.far=505
	cam.make_current()
	for i in 4: await process_frame
	for i in 3:
		RenderingServer.force_draw(false)
		await process_frame
	ensure(g.viewport.get_texture().get_image().save_png(shots.path_join(title+".png"))==OK,"image")
	g.camera.make_current()
	cam.queue_free()

func world(p: Vector2,h:=0.0) -> Vector3: return Vector3(p.x,Atlas.height(p)+h,p.y)

func run() -> void:
	if not OS.get_cmdline_user_args().is_empty():
		shots=OS.get_cmdline_user_args()[0]
		DirAccess.make_dir_recursive_absolute(shots)
	save_base="user://pine-check-%d/hero.json"%Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(save_base.get_base_dir())
	g=Game.new()
	g.profile_path=save_base
	g.character_data=Profile.defaults()
	g.map_loading_enabled=false
	root.add_child(g)
	g.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not g.initial_content_built: await g.initial_content_ready
	g._travel(Way.CITY)
	g.journal.close_page()
	await settle()
	g.set_physics_process(false)
	var r:=g.frontier_journey.ridge
	var p:=g.progress
	ensure(not p.learned("vine_pull") and not p.huawu_tracked and p.ridge_flags.is_empty() and not Closet.owned(save_base,{}).has(Ridge.HAT),"new profile")
	var gate:=Vector2(947,-106)
	g._ground_teleport(gate,0)
	await settle()
	await shot("01-西门望断松双峰",world(gate,2.65),Vector3(841,27,-132))
	var health:=g.health
	live_beasts=true
	for point: Vector2 in Ridge.HIGH:
		ensure(await walk(point),"upper route "+str(point))
		if failed: return
		r.tick(.20)
		if point==Ridge.BRIDGE_B:
			await shot("02-山腰锁链桥",world(Ridge.BRIDGE_B,3.9)+Vector3(-3,1,3),world(Ridge.LOOKOUT,4))
	live_beasts=false
	ensure(g.health==health and not r.foes.is_empty(),"safe mountain route above active patrols")
	ensure(p.ridge_flags.has("crossed") and p.ridge_flags.has("bridge") and p.ridge_flags.has("mill"),"foot crossing and discovery")
	g._refresh_hud()
	g.journal.open_page("map")
	var map=g.journal.page_content.find_child("PineRidgeChart",true,false)
	ensure(is_instance_valid(map) and map.visible and map.discovered.has("mill") and not map.discovered.has("wall"),"discovered map marks")
	g.journal.close_page()
	g._interact()
	r.teach()
	ensure(p.learned("vine_pull") and p.slots[6]=="vine_pull","forester taught and equipped")
	g.journal.close_page()
	r.use("forester")
	r.gift()
	ensure(Closet.owned(save_base,{}).has(Ridge.HAT),"shared inventory grant")
	g.journal.close_page()
	ensure(await walk(Ridge.CART+Vector2(0,1)),"cart")
	r.tick(1.0)
	var qi:=g.qi
	g._cast_slot(6)
	ensure(p.ridge_flags.has("cart_saved") and g.qi<qi,"use actual hotbar on moving cart")
	ensure(await walk(Ridge.FALL+Vector2(0,2)),"find falls")
	await shot("03-松涛瀑",world(Ridge.FALL,4)+Vector3(6,1,10),world(Ridge.FALL,5))
	g._ground_teleport(Ridge.FORK,0)
	await settle()
	for point: Vector2 in Ridge.LOW:
		ensure(await walk(point),"valley route "+str(point))
		if failed: return
	ensure(await walk(Vector2(863,-110)),"approach quarry")
	ensure(await walk(Ridge.OUTCROP),"ore visible from above")
	g._interact()
	ensure(p.ridge_flags.has("outcrop"),"harvest outcrop")
	r._stream_beasts(Ridge.WALL)
	var beast:=r.foes[0] as Beast
	beast.position=world(Ridge.WALL+Vector2(8,0))
	beast.home=Vector2(beast.position.x,beast.position.z)
	g._ground_teleport(Ridge.WALL+Vector2(2.3,0),0)
	await settle()
	beast.step(.016,g,r)
	ensure(beast.motion==Beast.Motion.PAW,"paw telegraph")
	for i in 77: beast.step(1.0/60,g,r)
	ensure(beast.motion==Beast.Motion.RUSH,"locked charge")
	g._ground_teleport(Ridge.WALL+Vector2(2.3,3.5),0)
	await settle()
	for i in 80:
		beast.step(1.0/60,g,r)
		if p.ridge_flags.has("breached"): break
		await physics_frame
	ensure(p.ridge_flags.has("breached"),"physical charge hit wall")
	ensure(await walk(Ridge.WALL),"reach ore")
	var before:=p.count(Way.METAL)
	g._interact()
	ensure(p.count(Way.METAL)==before+4,"collect ore")
	for point: Vector2 in Ridge.SHORT.slice(2):
		ensure(await walk(point),"cleared shortcut "+str(point))
		if failed: return
	g.cooldowns.clear()
	ensure(await walk(Ridge.LADDER+Vector2(2.4,6.5)),"return to old trail")
	g._cast_slot(6)
	ensure(p.ridge_flags.has("lowered"),"lower ladder")
	ensure(await walk(Ridge.LADDER+Vector2(2.1,8.8)),"walk around the ladder foot")
	ensure(await walk(Ridge.LADDER+Vector2(0,8.4)),"foot of ladder")
	ensure(await walk(Ridge.LADDER+Vector2(0,-1.4)),"climb")
	ensure(g.player.position.y>Atlas.height(Ridge.LADDER)+3.8,"reachable upper deck")
	p.huawu_stage=Way.Stage.OPEN
	p.timber_departure=Time.get_unix_time_from_system()-r.Freight.outbound_time()-22
	g._ground_teleport(Way.LEDGER,0)
	await settle()
	ensure(r.works().size()==2,"both initial choices")
	p.ridge_flags.erase("cart_saved")
	r.build("walkway")
	g.journal.close_page()
	ensure(r.works().is_empty(),"second delivery required")
	p.ridge_flags.cart_saved=true
	r.build("terrace")
	g.journal.close_page()
	ensure(r.works().is_empty() and p.ridge_flags.has("terrace") and p.ridge_flags.has("walkway"),"two builds")
	var inn:=View.Room.Streets.INN
	g._ground_teleport(inn+Vector2(0,6),0)
	await settle()
	for off: Vector2 in [Vector2(0,.1),Vector2(-4.7,.1),Vector2(-4.7,-2.8),Vector2(4.1,-2.8),Vector2(4.35,1.4),Vector2(1.35,1.5),Vector2(1.35,6.8)]:
		ensure(await walk(inn+off,4.5),"inn balcony "+str(off))
		if failed: return
	ensure(g.player.position.y>Atlas.height(inn)+3.15,"balcony deck height")
	var eye:=g.player.position+Vector3.UP*1.45
	var view_target:=world(View.RIVER_FALL,10.0)
	var ray:=PhysicsRayQueryParameters3D.create(eye,view_target,1,[g.player.get_rid()])
	var obstacle:=g.landscape.get_world_3d().direct_space_state.intersect_ray(ray)
	ensure(obstacle.is_empty() or obstacle.position.distance_to(view_target)<2.5,"waterfall sightline "+str(obstacle))
	await shot("04-花坞客栈望瀑",eye+eye.direction_to(view_target)*.90,view_target)
	g._ground_teleport(View.BANK,0)
	await settle()
	for point: Vector2 in [Vector2(359,-86),Vector2(335,-85),View.FLOWER_END]:
		ensure(await walk(point),"flower boardwalk "+str(point))
		if failed: return
	ensure(p.save()==OK,"save")
	var copy:=Progress.new(p.path)
	ensure(copy.ridge_flags==p.ridge_flags and copy.slots[6]=="vine_pull" and copy.count(Way.METAL)==p.count(Way.METAL),"reload")
	ensure(Closet.owned(save_base,{}).has(Ridge.HAT),"shared hat reload")
	print("PINE_RIDGE_CHECKS_OK ",p.ridge_flags)
	var dir:=ProjectSettings.globalize_path(save_base.get_base_dir())
	g.queue_free()
	await process_frame
	DirAccess.remove_absolute(Closet.directory(save_base).path_join(Ridge.HAT+".owned"))
	DirAccess.remove_absolute(Closet.directory(save_base))
	for file in DirAccess.get_files_at(dir): DirAccess.remove_absolute(dir.path_join(file))
	DirAccess.remove_absolute(dir)
	quit()
