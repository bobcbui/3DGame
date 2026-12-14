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
	await frames(2)
	await check_range()
	await check_herds()
	await check_crag()
	var store:=game.inventory
	game.free()
	for path in [file,store.path,file.get_basename()+".estate.json"]: DirAccess.remove_absolute(path)
	print("ESTATE_HUNTING_OK three loadouts, skill bar, target cycling and holster, mounted encounters, four brackets, three tracks, two lunges, exposed damage, loot and persisted respawns")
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
	var framed_shortcuts := ["MapQuickButton", "QuestQuickButton", "BagQuickButton", "CraftQuickButton",
		"SkillsQuickButton", "AttributesQuickButton", "HelpButton", "CreationModeButton", "CycleWeapon"]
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
	event.pressed=false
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
	assert(Game.Armory.IDS==["sword","staff","bow"])
	for slot in 3:
		game._switch_slot(slot)
		assert(game._gear_id()==Game.Armory.IDS[slot])
		assert(game.weapon_hand.bone_name=="J_Bip_R_Hand")
		assert(game.combat.loadout().size()==5)
		if slot in [Game.Weapon.BOW, Game.Weapon.STAFF]:
			var prop := game.weapon_view.get_child(0) as Node3D
			var fit := prop.transform
			game._set_holstered(true)
			assert(game.weapon_hand.bone_name=="J_Bip_C_Chest" and prop.transform.is_equal_approx(fit))
			game._set_holstered(false)
			var drawn := game.weapon_view.get_child(0) as Node3D
			assert(drawn.transform.is_equal_approx(fit))
	assert(game.armory.upgrade("staff"))
	assert(Game.Armory.new(Game.Inventory.new(file)).level("staff")==2)
	assert(Game.Profile.Collection.grant(file,"mint_jacket") in [OK,ERR_ALREADY_EXISTS])
	assert(game.armory.paint("staff","rally"))
	assert(Game.Armory.new(Game.Inventory.new(file)).finish("staff")=="rally")
	game._switch_slot(0)

func check_range() -> void:
	var rack:=game.estate.practice
	assert(rack.stations.size()==3)
	for id in rack.stations:
		await visit(Vector2(rack.stations[id].x,rack.stations[id].z+1.1))
		key(KEY_F)
		assert(game._trial==id and game._gear_id()==id)
		await visit(Game.Estate.RANGE_SITE+Vector2(0,22))
		assert(game._trial=="" and game._gear_id()=="sword")
	await visit(Game.Estate.RANGE_SITE+Vector2(0,2.8))
	key(KEY_F3)
	key(KEY_Z)
	assert(game.holstered and game.weapon_hand.bone_name=="J_Bip_C_Chest")
	key(KEY_Z)
	assert(not game.holstered)
	for board in game.estate.targets:
		game.combat.target=board
		key(KEY_E)
		key(KEY_E)
		await frames(45)
	assert(game.journal.target_count()==3)
	await visit(Game.Estate.STABLE_SITE,38)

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
	game._equip(Game.Weapon.BOW)
	game.combat.target=deer
	game.combat.cast(game,0)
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
	game._equip(Game.Weapon.BOW)
	game.combat.target=tiger
	game.combat.cast(game,0)
	var normal:=baseline-tiger.health
	assert(normal==Game.Combat.LOADOUTS[Game.Weapon.BOW][0][3],"ordinary hit %d" % normal)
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
	game.combat.target=tiger
	game.combat.cast(game,0)
	assert(baseline-tiger.health==roundi(normal*1.5),"vulnerable hit %d" % (baseline-tiger.health))
	var old_xp:=int(game.inventory.preference("hunter_xp",0))
	var receipt:=tiger.reward_key+"/"+game.inventory.player_id()
	game.combat.automatic=true
	for i in 830:
		if not is_instance_valid(game.activities.animal(herds.TIGER_ID)): break
		aim(game.combat.aim_point(tiger))
		for slot in [5,7,4,3,1]: game._skill(slot)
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
