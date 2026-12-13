extends SceneTree

const Game := preload("res://games/cultivation/cultivation_session.gd")
const Streets := preload("res://games/cultivation/cultivation_market_streets.gd")
const Freight := preload("res://games/cultivation/cultivation_timber_freight.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Preview := preload("res://games/cultivation/settlement_preview.gd")
const Way := Streets.Way
var g: Game
var shots := ""

func _initialize() -> void: _run.call_deferred()

func _settle() -> void:
	for i in 15: await physics_frame

func _walk(goal: Vector2) -> bool:
	var frames:=ceili(g._location().distance_to(goal)*22)+100
	for i in frames:
		var h:=g._location()
		if h.distance_to(goal)<.16: return true
		var dir:=h.direction_to(goal)
		g.player.velocity=Vector3(dir.x*4.5,-3.0,dir.y*4.5)
		g.player.move_and_slide()
		g.character.rotation.y=atan2(dir.x,dir.y)
		await physics_frame
	print("WALK_STOP ",g.player.position," target=",goal)
	return false

func _shot(title: String,eye: Vector3,at: Vector3) -> void:
	if shots.is_empty(): return
	var cam:=Camera3D.new()
	cam.fov=63
	g.landscape.add_child(cam)
	cam.position=eye
	cam.look_at(at)
	cam.make_current()
	for i in 4: await process_frame
	await RenderingServer.frame_post_draw
	assert(g.viewport.get_texture().get_image().save_png(shots.path_join(title+".png"))==OK)
	g.camera.make_current()
	cam.queue_free()

func _run() -> void:
	if not OS.get_cmdline_user_args().is_empty():
		shots=OS.get_cmdline_user_args()[0]
		DirAccess.make_dir_recursive_absolute(shots)
	g=Game.new()
	g.profile_path=""
	g.map_loading_enabled=false
	g.character_data=Profile.defaults()
	root.add_child(g)
	g.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not g.initial_content_built: await g.initial_content_ready
	g._travel(Way.CITY)
	g.journal.close_page()
	await _settle()
	g.set_physics_process(false)
	var center: Vector2=Streets.Atlas.by_id(Way.CITY).point
	g.progress.huawu_stage=Way.Stage.LEDGER
	g.progress.huawu_tracked=false
	for off: Vector2 in [Streets.GATE,Vector2(-7,0),Vector2(5,0)]:
		assert(await _walk(center+off),"main street")
	assert(await _walk(Way.LEDGER),"ledger door")
	assert(g.frontier_journey.action()=="ledger")
	g._interact()
	assert(g.progress.huawu_stage==Way.Stage.NAILS)
	g.journal.close_page()
	assert(await _walk(center+Vector2(9.65,4.8)),"along the timber office wall")
	g.yaw=PI*.5
	g.pitch=0
	g._update_camera(1.0)
	var close:=g._orbit_length
	assert(close<1.25,"camera should retract beside the wall")
	g.yaw=-PI*.5
	for i in 6: g._update_camera(1.0/60)
	var midway:=g._orbit_length
	for i in 70: g._update_camera(1.0/60)
	assert(midway<g._orbit_length and g._orbit_length>close+1.0,"camera should ease back out")
	assert(await _walk(Way.LEDGER))
	assert(await _walk(center+Vector2(5,0)))
	for i in range(3,Streets.LOOP.size()):
		assert(await _walk(center+Streets.LOOP[i]),"return alley")
	var origin:=Vector3(center.x,Streets.Atlas.height(center),center.y)
	await _shot("星渡木行街",origin+Vector3(-16,5,-5),origin+Vector3(5,2.5,6))
	for yaw_step in 80:
		g.yaw=yaw_step*TAU/40
		g._update_camera(.05)
		assert(g.camera.position.is_finite())
	g._ground_teleport(Way.DYE+Vector2(0,4.7),0)
	await _settle()
	assert(await _walk(Way.DYE),"dye shop door")
	g._interact()
	g.frontier_journey._try_robe()
	assert(g.journal.page_content.find_children("*","SubViewportContainer",true,false).size()>0)
	assert(g.progress.count(Way.ROBE)==0)
	g.journal.close_page()
	var inn:=Streets.INN
	g._ground_teleport(inn+Vector2(0,6),0)
	await _settle()
	for off: Vector2 in [Vector2(0,.1),Vector2(-4.7,.1),Vector2(-4.7,-2.8),Vector2(4.1,-2.8),Vector2(4.35,1.4)]:
		assert(await _walk(inn+off),"inn stairs")
	assert(g.frontier_journey.action()=="window")
	var room=g.landscape.frontier_view.market_rooms.inn
	var sill: Vector3=room.to_global(Vector3(5.00,4.98,1.40))
	var bridge:=Vector3(Way.CROSSING.x,8.55,Way.CROSSING.y)
	var ray:=PhysicsRayQueryParameters3D.create(sill,bridge,1,[g.player.get_rid()])
	assert(not g.landscape.get_world_3d().direct_space_state.intersect_ray(ray).is_empty())
	g._interact()
	assert(room.opened)
	await create_timer(.4).timeout
	var hit:=g.landscape.get_world_3d().direct_space_state.intersect_ray(ray)
	assert(hit.is_empty() or hit.position.distance_to(bridge)<2.0,"bridge view %s"%[hit])
	g._update_camera(1.0)
	assert(g.camera.global_position.distance_to(sill)<.03 and g.camera.fov==43)
	if not shots.is_empty():
		await RenderingServer.frame_post_draw
		assert(g.viewport.get_texture().get_image().save_png(shots.path_join("客栈推窗望花溪.png"))==OK)
	g._interact()
	assert(not room.opened)
	g._update_camera(1.0)
	assert(g.camera.fov!=43)
	g.progress.huawu_stage=Way.Stage.OPEN
	g.progress.timber_departure=Time.get_unix_time_from_system()
	g.frontier_journey.sync()
	var view=g.landscape.frontier_view
	for t: float in [0,8,40,Freight.outbound_time()]:
		var pose:=Freight.pose(t)
		var p: Vector3=pose.point
		view.freight_tick(t,Vector2(p.x,p.z),.016)
		assert(view.freight.position.distance_to(p)<.02 and view.freight.visible)
	g._travel(Way.CITY)
	g.journal.close_page()
	await _settle()
	var elapsed:=Time.get_unix_time_from_system()-g.progress.timber_departure
	assert(elapsed>=Freight.outbound_time())
	view.freight_tick(elapsed,Streets.UNLOAD,.016)
	assert(view.market_rooms.ledger.stock.visible and view.freight.visible)
	view.freight_tick(Freight.outbound_time()+6,Streets.UNLOAD,.016)
	await _shot("木行棚下卸货",origin+Vector3(18,3.15,1),origin+Vector3(11,1.2,6))
	view.freight_tick(Freight.outbound_time()+13,Streets.UNLOAD,.016)
	assert(view.timber_delivered and not view.freight.load_logs[0].visible)
	g.progress.timber_departure=Time.get_unix_time_from_system()-Freight.outbound_time()-20
	g.progress.path="user://market-check-%d.json"%Time.get_ticks_usec()
	assert(g.progress.save()==OK)
	var reloaded:=preload("res://games/cultivation/cultivation_progress.gd").new(g.progress.path)
	assert(absf(reloaded.timber_departure-g.progress.timber_departure)<.001 and reloaded.huawu_stage==Way.Stage.OPEN)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(g.progress.path))
	g.progress.path=""
	g._ground_teleport(Way.LEDGER,0)
	g._interact()
	assert(g.journal.page_content.find_child("DialogueText",true,false).text.contains("码进棚"))
	g.queue_free()
	await process_frame
	var browser:=preload("res://scripts/model_browser.gd").new()
	browser.profile=Profile.defaults()
	browser.catalog=browser.Catalog.new()
	root.add_child(browser)
	browser.find_child("SettlementPreviewButton",true,false).pressed.emit()
	var preview: Preview=browser.active_preview
	preview.query.text="鹤栖花坞"
	preview._apply()
	assert(preview.region.id==Way.VILLAGE)
	var live:=preview.records.duplicate(true)
	preview.query.text="43802"
	preview._apply()
	assert(preview.records!=live)
	preview._live_seed()
	assert(preview.records==live)
	preview._inspect_lot(0)
	preview._toggle_view()
	assert(preview.foot_mode and preview.avatar.visible and preview.list.item_count==live.size())
	preview._toggle_view()
	if not shots.is_empty():
		preview.query.text="星渡古城"
		preview._apply()
		for i in 5: await process_frame
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(shots.path_join("村镇资产预览.png"))==OK)
	browser.find_child("SettlementPreviewButton",true,false).pressed.emit()
	assert(browser.model_columns.visible)
	browser.queue_free()
	await process_frame
	print("MARKET_WALK_OK loop, indoor ledger, dye fitting, upstairs window, bridge sightline, delivery, seed inspector")
	quit()
