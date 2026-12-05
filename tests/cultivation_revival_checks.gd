extends SceneTree

const Session := preload("res://games/cultivation/cultivation_session.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Progress := preload("res://games/cultivation/cultivation_progress.gd")
const Book := preload("res://games/cultivation/cultivation_revival_book.gd")
const Sect := preload("res://games/cultivation/cultivation_sect.gd")
var game: Session
var path: String
var failed := false
var shots := ""

func _initialize() -> void: run.call_deferred()

func check(ok: bool, message: String) -> bool:
	if not ok and not failed:
		failed=true
		push_error("REVIVAL FAILED: "+message)
		quit(1)
	return ok

func start() -> void:
	game=Session.new()
	game.profile_path=path
	game.character_data=Profile.read(path)
	root.add_child(game)
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not game.initial_content_built: await game.initial_content_ready
	game.set_physics_process(false)
	for i in 5: await physics_frame

func go(point: Vector2) -> void:
	game.journal.close_page()
	game._ground_teleport(point,0)
	for i in 3: await physics_frame

func press(words: String) -> bool:
	for item in game.journal.page_content.find_children("*","Button",true,false):
		if item.text==words and not item.is_queued_for_deletion():
			item.pressed.emit()
			return true
	return check(false,"button "+words+" at "+str(game._location())+" on "+game.journal.page_title.text)

func interact(point: Vector2,id: String,button := "") -> bool:
	if Book.DISCIPLES.has(id) and id not in game.progress.revival.disciples:
		await go(point+Vector2(0,2.8))
		for i in 55:
			if game._location().distance_to(point)<.95: break
			var dir:=game._location().direction_to(point)
			game.player.velocity=Vector3(dir.x*4.3,-4.5,dir.y*4.3)
			game.player.move_and_slide()
			await physics_frame
		if not check(game._location().distance_to(point)<1.35 and absf(game.player.position.y-game.revival.view.people[id].get_parent().position.y)<1.1,"walk to recruit "+id+" "+str(game.player.position)): return false
	else:
		await go(point)
	if not check(game.revival.action()==id,"F "+id+" / "+game.revival.action()): return false
	game._interact()
	return button.is_empty() or press(button)

func photo(file: String,eye: Vector3,target: Vector3) -> void:
	if shots.is_empty(): return
	game.journal.close_page()
	game.journal.hide()
	game.camera.global_position=eye
	game.camera.look_at(target)
	game.camera.fov=52
	for i in 3:
		RenderingServer.force_draw(false)
		await process_frame
	var image:=game.viewport.get_texture().get_image()
	check(image.get_width()>640 and image.get_height()>360,"screenshot resolution")
	image.save_png(shots.path_join(file+".png"))
	game.journal.show()

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if args.size(): shots=args[0]
	if not shots.is_empty(): DirAccess.make_dir_recursive_absolute(shots)
	path="user://revival-check-%s/avatar.json"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	Profile.write(Profile.defaults(),path)
	var legacy:=Progress.path_for_profile(path)
	Profile.write_record({"format":Progress.FORMAT,"version":27,"spirit_stones":9,"guide_skipped":true},legacy)
	await start()
	var book:=game.progress.revival
	if not check(not book.sworn and game.progress.spirit_stones==9 and game.progress.guide_skipped,"old save"): return
	game.journal.open_page("quest")
	if not check(game.journal.page_content.find_child("SectRevivalQuest",true,false)!=null,"L quest"): return
	if not press("在舆图标出目的地"): return
	if not check(game.progress.marker_position().distance_to(Book.BOARD)<.1,"map target"): return
	await go(Sect.RECEPTION)
	game._interact()
	if not press("立愿中兴宗门"): return
	if not check(book.tracked and game._destination()==Book.threshold("hall"),"main quest tracking"): return
	var view:=game.revival.view
	var estate_target:=view.foot(Vector2(-93,-230))+Vector3.UP*2
	var estate_eye:=estate_target+Vector3(18,15,-19)
	await photo("01-营建坪废址",estate_eye,estate_target)
	if not await interact(Book.threshold("shop"),"shop","清理废墟，回收旧料"): return
	game.revival.apply("repair","shop")
	if not check("shop" not in book.repaired,"needs carpenter"): return
	if not await interact(Book.threshold("hall"),"hall","清理废墟，回收旧料"): return
	if not await interact(Book.threshold("hall"),"hall","动工修复"): return
	if not check(view.plots.hall.find_child("House_cottage_0",true,false)!=null,"built physical hall"): return
	if not await interact(Book.DISCIPLES.yu.point,"yu","邀请入宗"): return
	if not check(game.revival.action()!="yu" and view.people.yu.get_parent().position.distance_to(view.foot(Book.DISCIPLES.yu.home))<.55,"moved NPC"): return
	if not await interact(Book.threshold("shop"),"shop","动工修复"): return
	if not await interact(Book.DISCIPLES.lan.point,"lan","邀请入宗"): return
	if not await interact(Book.threshold("tower"),"tower","清理废墟，回收旧料"): return
	if not await interact(Book.threshold("tower"),"tower","动工修复"): return
	if not await interact(Book.DISCIPLES.ning.point,"ning","邀请入宗"): return
	if not check(book.repaired.size()==3 and book.disciples.size()==3,"restored roster"): return
	game.journal.open_page("quest")
	if not press("暂停主线追踪") or not check(not book.tracked,"pause tracking"): return
	if not press("追踪中兴宗门") or not check(book.tracked,"resume tracking"): return
	await photo("02-宗门重建",estate_eye,estate_target)
	if not await interact(Book.CORE,"core","守元阵"): return
	var layout: Dictionary={"west":"star","middle":"frost","east":"thunder"}
	for pad: String in layout:
		if not await interact(Book.PADS[pad],pad,Book.DEVICES[layout[pad]].title): return
	game.queue_free()
	await process_frame
	await start()
	book=game.progress.revival
	view=game.revival.view
	if not check(book.devices==layout and book.mode=="shelter" and book.disciples.size()==3,"reload loadout"): return
	if not await interact(Book.CORE,"core","试阵 · 探山"): return
	await go(Book.DISCIPLES.lan.point)
	game.revival.tick(.1)
	if not check(not game.revival.defending and book.victories==0,"interruption without reward"): return
	if not await interact(Book.CORE,"core","聚灵阵"): return
	# Isolate one volley from each device, with two targets close enough to share a thunder strike.
	var defense:=game.revival
	defense.remaining=4
	for i in 2:
		defense.spawn_beast()
		var enemy: Dictionary=defense.beasts.back()
		enemy.t=.84
		enemy.hp=30.0
		enemy.start=Book.BOUNDARY+Vector2(i*.6,-12)
		enemy.end=Book.BOUNDARY+Vector2(i*.6,0)
		enemy.model.position=view.foot(enemy.start.lerp(enemy.end,enemy.t))
	var a: Dictionary=defense.beasts[0]
	var b: Dictionary=defense.beasts[1]
	defense.fire("west","star")
	if not check(a.hp<30 and b.hp==30,"single target shot"): return
	defense.fire("middle","frost")
	if not check(a.slow>2 and b.slow==0,"frost slows target"): return
	var previous: float=a.hp
	defense.fire("east","thunder")
	if not check(a.hp<previous and b.hp<30,"thunder hits neighbors"): return
	for enemy: Dictionary in defense.beasts.duplicate(): defense.remove(enemy)
	for round_index in 4:
		if not await interact(Book.CORE,"core","试阵 · "+str(Book.WAVES[mini(round_index,2)])): return
		var hits: Dictionary={}
		for i in 600:
			game.revival.tick(.065)
			for pad: String in layout:
				if float(game.revival.cooldowns.get(pad,0))>0: hits[pad]=true
			for enemy in game.revival.beasts:
				if not check(not Sect.contains(enemy.model.position),"sect sanctuary"): return
			if i==85:
				if round_index==0:
					await photo("03-北界守山",view.foot(Book.CORE)+Vector3(6,7,-16),view.foot(Vector2(-91,-242))+Vector3.UP*1.4)
				game._interact()
			if not game.revival.defending: break
			await physics_frame
		if not check(book.victories==mini(round_index+1,3) and hits.size()==3,"wave and three devices "+str([round_index,book.victories,hits])): return
	if not check(game.progress.spirit_stones==81 and Progress.new(legacy).revival.victories==3,"one-time first clears saved"): return
	if not await interact(Book.PADS.west,"west","鸣雷盏"): return
	if not check(Progress.new(legacy).revival.devices.west=="thunder","replace device"): return
	if not await interact(Book.CORE,"core","开启北界巡防"): return
	await go(game.revival.WATCH_TRAIL.get_center())
	game.revival.tick(.05)
	if not check(game.revival.incursion and game.revival.defending and Progress.new(legacy).revival.last_alarm>0,"patrol triggered on trail"): return
	for i in 700:
		game.revival.tick(.06)
		if not game.revival.defending: break
		await physics_frame
	if not check(book.repelled==1 and game.progress.spirit_stones==87,"defeat patrol pack"): return
	await go(Book.CORE)
	game.revival.tick(.05)
	await go(game.revival.WATCH_TRAIL.get_center())
	game.revival.tick(.05)
	if not check(not game.revival.defending and Progress.new(legacy).revival.repelled==1,"patrol cooldown saved"): return
	if not await interact(Book.CORE,"core","暂停巡防"): return
	game.queue_free()
	for i in 18:
		OS.delay_msec(10)
		await process_frame
	for name in DirAccess.get_files_at(path.get_base_dir()): DirAccess.remove_absolute(path.get_base_dir().path_join(name))
	DirAccess.remove_absolute(path.get_base_dir())
	print("SECT_REVIVAL_OK old save, recruitment, physical rebuilding, map marker, three defenses, two formations, three waves, patrol, repeat rewards and reload")
	quit()
