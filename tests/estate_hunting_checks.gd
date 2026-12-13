extends SceneTree

const Game := preload("res://games/princess/princess_session.gd")
const Geo := Game.Estate.Geo
const Beast := Game.Wildling
var game: Game
var file := "user://estate-herds-%d.json" % OS.get_process_id()
var folder := ""

func _initialize() -> void:
	create_timer(115,true,false,true).timeout.connect(func(): quit(1))
	run.call_deferred()

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	if not args.is_empty():
		folder=args[0]
		assert(DirAccess.make_dir_recursive_absolute(folder)==OK)
	var arrival := Game.Profile.defaults()
	arrival.wardrobe = {"top":"cream_knit"}
	assert(Game.Profile.write(arrival,file)==OK)
	game=preload("res://games/princess/game.tscn").instantiate()
	game.profile_path=file
	root.add_child(game)
	if not game.initial_content_built:
		await game.initial_content_ready
	await frames(12)
	game._focused=true
	game._sync_lock()
	check_shortcut_hint_skin()
	game.estate.clock.follow_host(13.8)
	check_armory()
	await check_dressed_sights()
	await check_range()
	await check_herds()
	await check_crag()
	var store:=game.inventory
	game.free()
	for path in [file,store.path,file.get_basename()+".estate.json"]: DirAccess.remove_absolute(path)
	print("ESTATE_HUNTING_OK five pickups, real target fire, sights, two-hand grip and holster, mounted encounters, four brackets, three tracks, two lunges, exposed damage, loot and persisted respawns")
	quit()

func check_shortcut_hint_skin() -> void:
	var states := ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]
	var probe: Button = game.hud._shortcut("快捷键检查", "K", "", Callable())
	assert(probe.flat, "Keyboard shortcut button is not flat")
	for state: String in states:
		assert(probe.get_theme_stylebox(state) is StyleBoxEmpty, "Shortcut button has a visible surface: " + state)
	var probe_keycap := probe.find_child("Keycap", true, false) as Label
	assert(probe_keycap is Label, "Shortcut text is not a plain label")
	assert(probe_keycap.get_theme_constant("outline_size") == 0, "Shortcut text has a decorative outline")
	probe.free()
	for keycap: Label in game.hud.find_children("Keycap", "Label", true, false):
		assert(keycap.get_theme_constant("outline_size") == 0, "HUD shortcut text has a decorative outline")
	var framed_shortcuts := ["MapQuickButton", "QuestQuickButton", "BagQuickButton", "SkillsQuickButton", "HelpButton", "CreationModeButton"]
	for shortcut in game.hud.find_children("*", "Button", true, false):
		var keycap := shortcut.find_child("Keycap", true, false) as Label
		if keycap == null or shortcut.find_child("Contents", true, false) == null:
			continue
		if shortcut.name in framed_shortcuts:
			assert(not shortcut.flat, "Right quick-menu shortcut lost its button frame: " + str(shortcut.name))
			assert(shortcut.get_theme_stylebox("normal") is StyleBoxFlat, "Right quick-menu shortcut has no surface: " + str(shortcut.name))
			continue
		assert(shortcut.flat, "Visible HUD shortcut button is not flat: " + str(shortcut.name))
		for state: String in states:
			assert(shortcut.get_theme_stylebox(state) is StyleBoxEmpty, "HUD shortcut has a visible surface: " + str(shortcut.name) + " / " + state)
	for shortcut: Button in game.hud._weapon_buttons:
		assert(shortcut.flat, "Weapon shortcut button is not flat")
		for state: String in states:
			assert(shortcut.get_theme_stylebox(state) is StyleBoxEmpty, "Weapon shortcut has a visible surface: " + state)

func frames(count: int) -> void:
	for i in count: await physics_frame

func key(code: Key) -> void:
	var event:=InputEventKey.new()
	event.physical_keycode=code
	event.pressed=true
	game._input(event)

func held(code: Key,pressed: bool) -> void:
	var event:=InputEventKey.new()
	event.physical_keycode=code
	event.keycode=code
	event.pressed=pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func button(code: MouseButton,pressed: bool) -> void:
	var event:=InputEventMouseButton.new()
	event.button_index=code
	event.pressed=pressed
	game._input(event)

func visit(point: Vector2,ticks:=8) -> void:
	game._walk_to(game.estate.ground(point)+Vector3.UP*.06)
	await frames(ticks)
	game._update_location()
	game._refresh()

func aim(point: Vector3) -> void:
	var dir:=game.camera.global_position.direction_to(point)
	game.yaw=atan2(-dir.x,-dir.z)
	game.pitch=-asin(dir.y)
	game._update_camera(.02)

func still(title: String,eye: Vector3,focus: Vector3) -> void:
	if folder.is_empty(): return
	game.set_physics_process(false)
	game.camera.global_position=eye
	game.camera.look_at(focus)
	game.camera.fov=48
	for i in 3: await RenderingServer.frame_post_draw
	assert(game.viewport.get_texture().get_image().save_jpg(folder.path_join(title+".jpg"),.94)==OK)
	game.set_physics_process(true)
	game._update_camera(1.0)

func screen(title: String) -> void:
	if folder.is_empty(): return
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_jpg(folder.path_join(title+".jpg"),.94)==OK)

func check_armory() -> void:
	var gear:=game.armory
	assert(gear.selection(0)=="carbine" and gear.selection(1)=="auto_pistol" and gear.selection(2)=="sword")
	for slot in Game.Armory.SLOTS.size():
		for id: String in Game.Armory.SLOTS[slot]:
			assert(id in Game.Armory.FIELD_DAMAGE or id in Game.Armory.MELEE)
			assert(gear.choose(id))
			game._switch_slot(slot)
			assert(game._gear_id()==id,"slot %d selected %s but held %s" % [slot,id,game._gear_id()])
			assert(game.weapon_hand.get_meta("item_id")==id)
			if id in Game.Armory.FIELD_DAMAGE:
				assert(game.firearm.rounds==int(game.Firearm.Arsenal.PROFILES[id].capacity))
				assert(game.firearm.view_id==id and game.firearm.view.weapon!=null)
	var points:=gear.credits()
	assert(points>=4 and gear.upgrade("ak"))
	assert(gear.level("ak")==2 and gear.credits()==points-2)
	assert(Game.Armory.new(Game.Inventory.new(file)).level("ak")==2)
	assert(Game.Profile.Collection.grant(file,"mint_jacket") in [OK,ERR_ALREADY_EXISTS])
	assert(gear.owns_finish("rally") and gear.paint("ak","rally"))
	assert(Game.Armory.new(Game.Inventory.new(file)).finish("ak")=="rally")
	gear.choose("carbine")
	game._switch_slot(0)
	gear.choose("auto_pistol")
	game._switch_slot(1)
	gear.choose("sword")
	game._switch_slot(2)
	gear.choose("carbine")
	game._switch_slot(0)

func check_dressed_sights() -> void:
	await visit(Game.Estate.RANGE_SITE+Vector2(0,2.8))
	var outfits := Game.Profile.Collection
	var rifle := game.firearm.view.weapon
	for top: String in ["cream_knit", "mint_jacket", "night_jacket", ""]:
		if top in ["mint_jacket","night_jacket"]:
			assert(outfits.grant(file,top) in [OK,ERR_ALREADY_EXISTS])
		if top!="cream_knit":
			game._show("bag")
			game._wear("top",top)
			game._show("")
		assert(game.hud.aim_mark.visible)
		button(MOUSE_BUTTON_RIGHT,true)
		assert(game._ranged_aiming() and not game.hud.aim_mark.visible)
		await frames(24)
		aim(game.estate.targets[1].get_node("PlateCenter").global_position)
		await frames(4)
		var view := game.firearm.view
		assert(view.visible and view.weapon == rifle and view.aim_weight > .95)
		var worn := game.character.wardrobe_nodes.get("top") as MeshInstance3D
		var found_top := false
		for piece: MeshInstance3D in view.arms.find_children("*","MeshInstance3D",true,false):
			for i in piece.mesh.get_surface_count():
				var paint := piece.get_active_material(i) as ShaderMaterial
				assert(not paint.get_shader_parameter("wardrobe_hidden"))
				if piece.has_meta("item_id"):
					assert(worn and piece.get_meta("item_id")==top)
					assert(paint==worn.get_active_material(0))
					found_top=true
		assert(found_top==not top.is_empty())
		if top=="mint_jacket": await screen("薄荷夹克持枪瞄准")
		if top=="night_jacket": await screen("夜蓝上衣持枪瞄准")
		button(MOUSE_BUTTON_RIGHT,false)
		assert(game.hud.aim_mark.visible)
	for top: String in ["mint_jacket","night_jacket"]:
		DirAccess.remove_absolute(outfits.directory(file).path_join(top+".owned"))
	DirAccess.remove_absolute(outfits.directory(file))

func check_range() -> void:
	var rack:=game.estate.practice
	var store:=game.inventory
	var initial: Dictionary=store.data.items.duplicate()
	assert(game.combat.equipped==Game.Weapon.GUN and game.firearm.id=="carbine")
	assert(rack.stations.size()==13 and rack.stations.size()==Game.Estate.RangeRack.SLOTS.size())
	var base:=game.estate.ground(Game.Estate.RANGE_SITE)
	for id: String in rack.SLOTS:
		var station:=rack.stations[id]
		await visit(Vector2(station.x,station.z+.92))
		assert(game._near()=="range_"+id,game._near())
		key(KEY_F)
		assert(game._trial==id and game._gear_id()==id and is_instance_valid(game.weapon_view))
		if id in Game.Armory.FIELD_DAMAGE:
			assert(game.firearm.view_id==id and game.firearm.view.weapon!=null)
			await frames(4)
			var k:=game.character.skeleton
			var wrist:=k.to_global(k.get_bone_global_pose(game.character.motion.limbs[1].hand).origin)
			var other:=k.to_global(k.get_bone_global_pose(game.character.motion.limbs[0].hand).origin)
			var support:=game.weapon_view.to_global(game.weapon_view.support)
			assert(wrist.distance_to(game.weapon_view.global_position)<.14,"trigger %s %f" % [id,wrist.distance_to(game.weapon_view.global_position)])
			assert(other.distance_to(support)<.18,"support %s %f" % [id,other.distance_to(support)])
	assert(store.data.items==initial)
	await still("靶场五个武器展位",base+Vector3(7.4,4.4,19),base+Vector3(0,.98,7.4))
	# Leave the racks for the firing line while retaining the borrowed rifle.
	await visit(Game.Estate.RANGE_SITE+Vector2(0,20))
	await visit(Game.Estate.RANGE_SITE+Vector2(0,2.8))
	key(KEY_X)
	assert(game.holstered and game.weapon_hand.bone_name=="J_Bip_C_Chest")
	var count:=game.firearm.rounds
	button(MOUSE_BUTTON_LEFT,true)
	button(MOUSE_BUTTON_LEFT,false)
	assert(not game.holstered and game.firearm.rounds==count and game.weapon_hand.bone_name=="J_Bip_R_Hand")
	await frames(12)
	var body:=game.character.global_position
	await still("靶场双手持枪",body+Vector3(2.55,1.66,-1.80),body+Vector3(0,1.15,-.12))
	key(KEY_X)
	button(MOUSE_BUTTON_RIGHT,true)
	assert(game._first_person_view() and not game.holstered,
		"first %s aimed %s ready %s locked %s holstered %s weapon %s outing %s page %s" %
		[game._first_person_view(),game._aim,game._ranged_ready(),game._locked,game.holstered,game._gear_id(),game.outings.tool_active(),game._page])
	await frames(18)
	var board: Node3D=game.estate.targets[1].get_node("PlateCenter")
	aim(board.global_position)
	await frames(8)
	await screen("靶场右键瞄准")
	button(MOUSE_BUTTON_LEFT,true)
	await frames(39)
	button(MOUSE_BUTTON_LEFT,false)
	assert(count-game.firearm.rounds>=3 and (game.journal.targets & 2)!=0,"rounds %d marks %d" % [game.firearm.rounds,game.journal.targets])
	var fired:=game.firearm.rounds
	button(MOUSE_BUTTON_RIGHT,false)
	await frames(18)
	assert(not game._first_person_view() and game.firearm.rounds==fired)
	key(KEY_R)
	assert(game.firearm.reload_left>0)
	await frames(200)
	assert(game.firearm.rounds==int(Game.Firearm.Arsenal.PROFILES[game.firearm.id].capacity))
	# A quick swap returns to the same magazine; stow and sprint keep the gun out of ADS.
	button(MOUSE_BUTTON_LEFT,true)
	button(MOUSE_BUTTON_LEFT,false)
	var partial:=game.firearm.rounds
	for id: String in ["machine_gun","crystal_carbine"]:
		var station:=rack.stations[id]
		await visit(Vector2(station.x,station.z+.9))
		key(KEY_F)
	assert(game.firearm.magazines.get("carbine",game.firearm.rounds)==partial)
	key(KEY_CTRL)
	assert(game.combat.evasive)
	await visit(Game.Estate.STABLE_SITE,38)
	assert(game._trial=="" and game.combat.equipped==Game.Weapon.GUN and game.firearm.id=="carbine")
	for id: String in Game.Armory.FIELD_DAMAGE:
		assert(game.firearm.allowed(store,id),"Starter armory withheld %s" % id)

func check_herds() -> void:
	var herds:=game.activities.herds
	game._walk_to(game.horse.position+Vector3(0,.07,1.4))
	await frames(6)
	key(KEY_F)
	assert(game.mounted,game._near())
	await visit(Geo.CAMPS[0])
	game.yaw=atan2(-24.0,81.0)
	held(KEY_W,true)
	held(KEY_SHIFT,true)
	for i in 470:
		if game.player.position.distance_to(game.estate.ground(herds.route_sites[1]))<27: break
		await physics_frame
	held(KEY_W,false)
	held(KEY_SHIFT,false)
	await frames(16)
	assert(game.mounted and game.player.position.z< -625 and not game.activities.hunt_started)
	assert(herds.live.has(-8) and herds.live.has(-9) and herds.live.has(-10))
	var center: Vector3=game.activities.animal(-8).position.lerp(game.activities.animal(-10).position,.5)
	await still("主猎道常驻鹿群",center+Vector3(5.8,2.7,9.5),center+Vector3.UP*.95)
	game._dismount(true)
	await frames(8)
	for zone in Geo.LEVELS.size():
		var site:=Vector2.INF
		for at: Vector2 in herds.route_sites.values():
			if Geo.biome(at)==zone:
				site=at
				break
		assert(site.is_finite())
		await visit(site+Vector2(11,8),55)
		assert(not herds.live.is_empty() and game.hud.area.text.contains(Geo.NAMES[zone]))
		var seen:=0
		for mob: Beast in herds.live.values():
			if Geo.biome(Vector2(mob.home.x,mob.home.z))!=zone or mob.kind==Beast.TIGER: continue
			var band: Vector2i=Geo.LEVELS[zone]
			assert(mob.level>=band.x and mob.level<=band.y)
			seen+=1
		assert(seen>=2)
	await visit(herds.route_sites[1]+Vector2(4,9),52)
	var deer:=game.activities.animal(-8)
	assert(is_instance_valid(deer) and deer.kind==0)
	var health:=deer.health
	game._equip(Game.Weapon.GUN)
	button(MOUSE_BUTTON_RIGHT,true)
	aim(game.combat.aim_point(deer))
	button(MOUSE_BUTTON_LEFT,true)
	button(MOUSE_BUTTON_LEFT,false)
	assert(deer.health<health)
	var remaining:=deer.health
	await visit(Game.Estate.RANGE_SITE,51)
	assert(herds.live.is_empty())
	await visit(herds.route_sites[1]+Vector2(4,9),52)
	assert(game.activities.animal(-8).health==remaining)
	button(MOUSE_BUTTON_RIGHT,false)

func check_crag() -> void:
	for i in Geo.TIGER_TRAIL.size()-1:
		await visit(Geo.TIGER_TRAIL[i],13)
		assert(game._near()=="tiger_track_"+str(i))
		key(KEY_F)
		assert(game.hud._waypoints[0]==Geo.TIGER_TRAIL[i+1] and game.inventory.preference("white_crag_track",0)==i+1)
	var herds:=game.activities.herds
	await visit(Geo.WHITE_CRAG+Vector2(32,11),52)
	var tiger:=game.activities.animal(herds.TIGER_ID)
	assert(tiger and tiger.level==18 and tiger.tiger_legs.size()==4 and tiger.tiger_head and tiger.tiger_tail)
	var pos:=tiger.position
	await still("白石崖白虎",pos+tiger.basis*Vector3(2.8,2.10,5.35),pos+tiger.basis*Vector3(0,1.43,.38))
	await visit(Vector2(pos.x,pos.z)+Vector2(10,4),3)
	for i in 100:
		if tiger.tiger_move==Beast.TigerMove.WARN: break
		await physics_frame
	assert(tiger.tiger_move==Beast.TigerMove.WARN and tiger.telegraph.visible and tiger.pounces==0)
	var direction:=tiger.tiger_dir
	game._refresh()
	assert(game.hud.task.text.contains("闪避"))
	await still("白虎飞扑预警",tiger.position+tiger.basis*Vector3(9.4,7.2,6),tiger.position+direction*3.5+Vector3.UP*.45)
	var baseline:=tiger.health
	game._equip(Game.Weapon.GUN)
	button(MOUSE_BUTTON_RIGHT,true)
	aim(game.combat.aim_point(tiger))
	button(MOUSE_BUTTON_LEFT,true)
	button(MOUSE_BUTTON_LEFT,false)
	var normal:=baseline-tiger.health
	assert(normal==Game.Firearm.FIELD_DAMAGE.carbine,"ordinary hit %d" % normal)
	var step_aside:=game.player.position+tiger.tiger_dir.cross(Vector3.UP)*3.5
	game._walk_to(game.estate.ground(Vector2(step_aside.x,step_aside.z))+Vector3.UP*.05)
	assert(tiger.tiger_dir==direction)
	var lunges:=0
	var previous:=tiger.tiger_move
	for i in 240:
		await physics_frame
		if previous!=tiger.tiger_move and tiger.tiger_move==Beast.TigerMove.POUNCE: lunges+=1
		previous=tiger.tiger_move
		if tiger.tiger_move==Beast.TigerMove.EXPOSED: break
	assert(lunges==2 and tiger.tiger_move==Beast.TigerMove.EXPOSED and game.health>0)
	# A player can turn around to punish the second leap.
	game._update_camera(1)
	baseline=tiger.health
	aim(game.combat.aim_point(tiger))
	button(MOUSE_BUTTON_LEFT,true)
	button(MOUSE_BUTTON_LEFT,false)
	assert(baseline-tiger.health==roundi(normal*1.5),"vulnerable hit %d" % (baseline-tiger.health))
	var old_xp:=int(game.inventory.preference("hunter_xp",0))
	var receipt:=tiger.reward_key+"/"+game.inventory.player_id()
	button(MOUSE_BUTTON_LEFT,true)
	for i in 830:
		if not is_instance_valid(game.activities.animal(herds.TIGER_ID)): break
		aim(game.combat.aim_point(tiger))
		await physics_frame
	button(MOUSE_BUTTON_LEFT,false)
	button(MOUSE_BUTTON_RIGHT,false)
	assert(not herds.live.has(herds.TIGER_ID) and game.health>0)
	var saved:=Game.Inventory.new(file)
	var xp:=int(saved.preference("hunter_xp",0))
	assert(xp>old_xp and saved.hunter_level()>1 and saved.data.last_boss.get("species")==Beast.TIGER)
	assert(saved.count(Game.Inventory.TIGER_CLOTH)==1 and saved.count(Game.Inventory.CRYSTAL_CARBINE)==0)
	assert(game.horse.tiger_cloth and game.horse.cloth_surface>=0)
	assert(saved.claim_hunt(receipt,{"boss":true,"species":Beast.TIGER}) and saved.preference("hunter_xp",0)==xp)
	assert(float(saved.preference("herd_respawns",{}).get(str(herds.TIGER_ID),0))>Time.get_unix_time_from_system()+450)
	await visit(Game.Estate.RANGE_SITE,54)
	await visit(Geo.WHITE_CRAG+Vector2(20,4),54)
	assert(not herds.live.has(herds.TIGER_ID))
	var elapsed:=Time.get_unix_time_from_system()+500
	var distant:=Geo.WHITE_CRAG+Vector2(79,0)
	var desired: Dictionary={}
	var watchers: Array=[{"point":distant},{"point":Geo.WHITE_CRAG}]
	herds._want(desired,herds.TIGER_ID,Geo.WHITE_CRAG,Beast.TIGER,18,distant,elapsed,watchers)
	assert(desired.is_empty())
	watchers.pop_back()
	herds._want(desired,herds.TIGER_ID,Geo.WHITE_CRAG,Beast.TIGER,18,distant,elapsed,watchers)
	assert(desired.has(herds.TIGER_ID))
