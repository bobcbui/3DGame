extends SceneTree

const Session:=preload("res://games/cultivation/cultivation_session.gd")
const Profile:=preload("res://scripts/character_profile.gd")
const Progress:=preload("res://games/cultivation/cultivation_progress.gd")
const E:=preload("res://games/cultivation/cultivation_revival_book.gd")
const B:=preload("res://games/cultivation/cultivation_opening_book.gd")
var game: Session
var path: String
var shots: String
var failed:=false

func _initialize() -> void: run.call_deferred()

func ok(value: bool,msg: String) -> bool:
	if not value and not failed:
		failed=true
		push_error("OPENING FAILED "+msg)
		quit(1)
	return value

func load_game() -> void:
	game=Session.new()
	game.profile_path=path
	game.character_data=Profile.read(path)
	root.add_child(game)
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not game.initial_content_built: await game.initial_content_ready
	game.set_physics_process(false)
	for i in 4: await physics_frame

func go(p: Vector2) -> void:
	game.journal.close_page()
	game._ground_teleport(p,0)
	for i in 3:
		game.opening.tick(1.0/60)
		await physics_frame

func press(label: String) -> bool:
	for b in game.journal.page_content.find_children("*","Button",true,false):
		if b.text==label and not b.is_queued_for_deletion():
			b.pressed.emit()
			return true
	return ok(false,label+" under "+game.journal.page_title.text+" @ "+str(game._location()))

func talk(p: Vector2,button: String) -> bool:
	await go(p)
	game._interact()
	return press(button)

func walk(p: Vector2,limit:=700) -> bool:
	game.journal.close_page()
	for i in limit:
		var at:=game._location()
		if at.distance_to(p)<.15: return true
		var d:=at.direction_to(p)
		game.player.velocity=Vector3(d.x*3.6,-3.3,d.y*3.6)
		game.player.move_and_slide()
		game.opening.tick(1.0/60)
		await physics_frame
	return ok(false,"walk blocked "+str(game.player.position)+" to "+str(p))

func between(p: Vector2,button: String) -> bool:
	await go(p+Vector2(0,2.25))
	if not await walk(p+Vector2(0,.65)): return false
	game._interact()
	return press(button)

func bridge_photo() -> void:
	if shots.is_empty(): return
	var vp:=SubViewport.new()
	vp.size=Vector2i(1080,640)
	vp.world_3d=game.landscape.get_world_3d()
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	game.add_child(vp)
	var camera:=Camera3D.new()
	vp.add_child(camera)
	var center:=game.player.global_position
	camera.global_position=center+Vector3(-10,5.5,-4.3)
	camera.look_at(center+Vector3.UP*.4)
	camera.fov=52
	camera.current=true
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(shots)
	vp.get_texture().get_image().save_png(shots.path_join("与凤榆验桥.png"))
	vp.queue_free()

func play_defense(lose: bool) -> void:
	game.journal.close_page()
	var rev:=game.revival
	for i in 850:
		if lose:
			for id: String in E.PADS: rev.cooldowns[id]=999
		rev.tick(.06)
		if not rev.defending: return
		await physics_frame
	ok(false,"defense did not end")

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	shots=args[0] if args.size()>0 else ""
	var full_cohort:=not shots.is_empty() or OS.get_environment("OPENING_FULL_COHORT")=="1"
	var chosen: String="su" if full_cohort else "he"
	var art: String="spark" if full_cohort else "restore"
	path="user://opening-check-%d/avatar.json"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	Profile.write(Profile.defaults(),path)
	var old:={"sworn":true,"cleared":E.BUILDINGS.keys(),"repaired":E.BUILDINGS.keys(),"disciples":E.DISCIPLES.keys(),"mode":"surge","devices":{"west":"star","middle":"frost","east":"thunder"},"victories":3}
	Profile.write_record({"format":Progress.FORMAT,"version":28,"sect_revival":old},Progress.path_for_profile(path))
	await load_game()
	var b:=game.progress.opening
	if not ok(not b.active and game.progress.revival.victories==3,"migrate"): return
	if not await talk(E.BOARD,"筹办首届开山礼"): return
	if not await talk(B.HOME.yu,"查看栈道修缮图"): return
	if not press("在舆图标出木料") or not ok(game.progress.marker_position().distance_to(B.TIMBER)<.01,"map timber"): return
	if not await talk(B.TIMBER,"检查有水渍的断面") or not ok(not b.timber,"bad wood"): return
	if not await talk(B.TIMBER,"选年轮密实的杉料"): return
	if not await between(B.NOVICES.he.point,B.NOVICES.he.promise): return
	if not await between(B.NOVICES.qiao.point,B.NOVICES.qiao.promise): return
	if not await between(B.NOVICES.su.point,"容我再想想"): return
	if not ok(b.met.size()==3 and b.invited.size()==2,"selective roster"): return
	if full_cohort and not await between(B.NOVICES.su.point,B.NOVICES.su.promise): return
	if not await talk(B.HOME.yu,"邀约同行"): return
	game.journal.open_page("quest")
	if not press("定位凤榆"): return
	var found:=game.opening.actor("yu").global_position
	if not ok(game.progress.marker_position().distance_to(Vector2(found.x,found.z))<.1,"mark real NPC"): return
	if not await talk(B.FINDS.yu.point,"一起察看"): return
	var mid:=B.BRIDGE_A.lerp(B.BRIDGE_B,.5)
	var ground:=game.landscape.ground_height(mid.x,mid.y)
	var top:=game.opening.deck_height(mid)
	if not ok(top-ground>3 and game.landscape.road_height_at(mid.x,mid.y)<top-3,"real gap"): return
	await go(B.BRIDGE_A)
	game.progress.learn("vine_pull")
	game.progress.assign("vine_pull",6)
	game._cast_slot(6)
	if not ok(b.lifted and absf(game.landscape.road_height_at(mid.x,mid.y)-top)<.02,"active vine skill and deck"): return
	game.queue_free()
	await process_frame
	await load_game()
	b=game.progress.opening
	if not ok(b.lifted and not b.inspected and b.follower=="yu","resume before inspection"): return
	await go(B.BRIDGE_A+Vector2(0,.5))
	if not await walk(mid): return
	if not ok(absf(game.player.position.y-top)<.35,"standing on deck over ravine"): return
	await bridge_photo()
	if not await walk(B.BRIDGE_B): return
	game._interact()
	if not press("与凤榆检查桥榫") or not ok(b.inspected,"cross with carpenter"): return
	game.journal.close_page()
	if not await walk(B.BRIDGE_EXIT): return
	if not await talk(B.HOME.lan,"邀约同行") or not await talk(B.FINDS.lan.point,"一起察看"): return
	if not await talk(E.threshold("hall"),"歇到傍晚"): return
	if not await talk(B.HOME.ning,"领取巡山信"): return
	if not await talk(B.TRACKS[0],"拓下兽踪"): return
	if not await talk(B.HOME.ning,"邀约同行") or not await talk(B.FINDS.ning.point,"一起察看"): return
	if not ok(b.finds.size()==3,"three companion finds"): return
	if not await talk(B.HOME.lan,"开始校阵"): return
	await play_defense(true)
	if not ok(b.reports==1 and b.last_report.lanes[1].sent==0 and b.last_report.lanes[0].leaked>0,"actual flank breaches"): return
	if not await talk(B.HOME.lan,"开始校阵"): return
	await play_defense(false)
	if not ok(b.reports==2 and b.last_report.lanes[1].sent==8 and b.last_report.lanes[1].stopped>0,"next clustered report"): return
	if not await talk(B.TOWER,"翻阅守山录") or not ok(b.ready(),"review and prerequisites"): return
	if not await talk(B.BELL,"确认名册，鸣钟开山"): return
	for id: String in E.BUILDINGS:
		game.journal.close_page()
		var approaches: Dictionary={
			"hall":[Vector2(-78,-226.4),Vector2(-91,-227),Vector2(-92.4,-229),E.threshold("hall")],
			"shop":[Vector2(-92.4,-229),Vector2(-91,-227),E.threshold("shop")],
			"tower":[Vector2(-91.7,-226.8),Vector2(-92,-219),E.threshold("tower")]}
		for waypoint: Vector2 in approaches[id]:
			if not await walk(waypoint): return
		for i in 110:
			game.opening.tick(1.0/60)
			await physics_frame
		game._interact()
		if not press("带新弟子认门"): return
	if not ok(b.rite==B.Rite.TEACH,"guided visits"): return
	if not await talk(B.BELL,"传法给"+str(B.NOVICES[chosen].name)) or not press(B.LESSONS[art]): return
	if not ok(b.rite==B.Rite.COMPLETE and b.pupil==chosen and b.lesson==art and game.opening.view.plaques!=null,"graduation"): return
	for i in 8:
		if DisplayServer.get_name()!="headless": RenderingServer.force_draw(false)
		await process_frame
	var file:=B.photo_path(game.progress.path)
	if not shots.is_empty():
		if not ok(FileAccess.file_exists(file),"real group portrait"): return
		DirAccess.make_dir_recursive_absolute(shots)
		var img:=Image.load_from_file(file)
		if not ok(img.get_size()==Vector2i(1080,640),"portrait pixels"): return
		img.save_png(shots.path_join("首届开山合影.png"))
		game.journal.open_page("quest")
		if not press("查看开山合影") or not ok(game.journal.find_child("OpeningPortrait",true,false)!=null,"read album"): return
	game.queue_free()
	await process_frame
	await load_game()
	b=game.progress.opening
	if not ok(b.pupil==chosen and b.met.size()==3 and b.invited.size()==(3 if full_cohort else 2) and b.last_report.lanes[1].sent==8,"persisted history"): return
	if not await talk(B.HOME_PUPILS.qiao,"邀约同行"): return
	if not await talk(E.threshold("hall"),"赴下旬义诊日"): return
	if not await talk(B.CLINIC,"一起照料渡客"): return
	if not ok(b.clinic_done==b.day and game.progress.xp==12,"promised clinic with junior"): return
	if not await talk(b.novice_point(chosen),"演示"+str(B.LESSONS[art])): return
	await go(B.CLINIC)
	game.journal.close_page()
	game.opening.use("he","clinic")
	if not ok(game.progress.xp==12,"once per clinic day"): return
	game.queue_free()
	for i in 20:
		OS.delay_msec(10)
		await process_frame
	var dir:=path.get_base_dir()
	for f in DirAccess.get_files_at(dir): DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)
	print("OPENING_OK bridge crossing, agreements, companions, lanes, rite, names, clinic and reload")
	quit()
