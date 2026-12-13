extends SceneTree

const Game := preload("res://games/princess/princess_session.gd")
const Beast := Game.Wildling
const Herds := preload("res://games/princess/estate_herds.gd")
var profile := "user://estate-bestiary-%s.json"%OS.get_process_id()
var game: Game

func _initialize() -> void:
	create_timer(150,true,false,true).timeout.connect(func(): quit(1))
	run.call_deferred()

func frames(n: int) -> void:
	for i in n: await physics_frame

func photo(label: String) -> void:
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://build/estate-fauna/"+label+".png")

func press(id: String) -> void:
	var button:=game.hud._page_body.find_child(id,true,false) as Button
	assert(button!=null and button.is_visible_in_tree(),id)
	button.pressed.emit()

func run() -> void:
	assert(Game.Profile.write(Game.Profile.defaults(),profile)==OK)
	game=preload("res://games/princess/game.tscn").instantiate()
	game.profile_path=profile
	root.add_child(game)
	if not game.initial_content_built:
		await game.initial_content_ready
	await frames(16)
	game._focused=true
	game._sync_lock()
	game.estate.clock.follow_host(13.8)
	game._show("quest")
	press("OpenBestiary")
	assert(game._page=="bestiary")
	var seen: Dictionary={}
	for i in 5:
		press("Region%d"%i)
		await frames(3)
		var tiles:=game.hud._page_body.find_children("Species*","Button",true,false)
		assert(tiles.size()>=3)
		for tile: Button in tiles:
			assert(not seen.has(tile.name))
			seen[tile.name]=true
			var preview:=tile.find_children("*","TextureRect",true,false).front() as TextureRect
			assert(preview.texture is AtlasTexture)
			assert(preview.texture.atlas.get_size()==Vector2(Beast.Fauna.atlas_size()))
			var kind := int(str(tile.name).trim_prefix("Species"))
			assert(preview.texture.region==Rect2(Beast.Fauna.portrait_rect(kind)))
			assert(tile.get_global_rect().end.x<=game.hud._page_panel.get_global_rect().end.x)
		var view = game.hud._beast_view
		assert(view.view.own_world_3d and view.actor and view.actor.kind==view.kind)
		if i==0:
			assert(view.kind==Beast.Fauna.DEW_SLIME)
			await photo("guide-0")
			var fox := game.hud._page_body.find_child("Species11",true,false) as Button
			fox.mouse_entered.emit()
			await frames(14)
			assert(view.kind==11 and view.actor.visual)
			var home: Transform3D = view.camera.transform
			var button := InputEventMouseButton.new()
			button.button_index = MOUSE_BUTTON_LEFT
			button.pressed = true
			view.lens.gui_input.emit(button)
			var drag := InputEventMouseMotion.new()
			drag.relative = Vector2(95,15)
			view.lens.gui_input.emit(drag)
			assert(not view.camera.transform.is_equal_approx(home))
			var span: float = view.camera.size
			button.button_index = MOUSE_BUTTON_WHEEL_UP
			view.lens.gui_input.emit(button)
			assert(view.camera.size<span)
			button.button_index = MOUSE_BUTTON_LEFT
			button.double_click = true
			view.lens.gui_input.emit(button)
			assert(view.camera.transform.is_equal_approx(home))
			await frames(2)
			await photo("guide-fox")
		if i==3 or i==4: await photo("guide-%d"%i)
	assert(seen.size()==Beast.SPECIES.size())
	press("Species47")
	assert(game._page=="quest" and game.hud._beast_view==null)
	press("OpenBestiary")
	press("Region3")
	press("Species6")
	assert(game._page=="" and game.hud._waypoints[0]==Herds.Geo.CAMPS[3])
	var herds:=game.activities.herds
	for id: int in Herds.GUARDIANS:
		if id==Herds.TIGER_ID: continue
		var row: Array=Herds.GUARDIANS[id]
		var point: Vector2=row[0]
		game._show("quest")
		press("OpenBestiary")
		press("Region%d"%Herds.Geo.biome(point))
		press("Species%d"%row[1])
		assert(game._page=="" and game.hud._waypoints[0]==point)
		game._walk_to(game.estate.ground(point+Vector2(0,17))+Vector3.UP*.06)
		herds.scan_left=0
		await frames(13)
		game._update_location()
		game._refresh()
		var boss:=game.activities.animal(id)
		assert(is_instance_valid(boss) and boss.kind==row[1] and boss.level==row[2])
		assert(boss.attack and boss.is_visible_in_tree())
		assert(absf(boss.position.y-boss.home.y)<2.)
		if DisplayServer.get_name()!="headless":
			game.set_physics_process(false)
			game.camera.global_position=boss.position+Vector3(4,3.6,8.)
			game.camera.look_at(boss.position+Vector3.UP*1.6)
			game.camera.fov=44
			await photo("wild-%d"%boss.kind)
			game.set_physics_process(true)
		var near:=Vector2(boss.position.x,boss.position.z)+Vector2(0,5)
		game._walk_to(game.estate.ground(near)+Vector3.UP*.06)
		await frames(5)
		assert(boss.attack.visible and boss.warmup>0. and boss.attack.covers(game.player.position))
		assert(not boss.attack.covers(game.player.position+Vector3.RIGHT*15))
		if DisplayServer.get_name()!="headless":
			game.set_physics_process(false)
			game.camera.global_position=boss.position+(Vector3(-11.,12.,-4.) if boss.kind==Beast.Fauna.TORTOISE else Vector3(3.,10.,13.))
			game.camera.look_at(game.player.position.lerp(boss.position,.4))
			game.camera.fov=60
			await photo("warning-%d"%boss.kind)
			game.set_physics_process(true)
		print("FOUND ",Beast.SPECIES[boss.kind][0]," ",point)
		boss.participants[game.inventory.player_id()]="hunter"
		game.activities._settle_animal(game,id)
		assert(not herds.live.has(id) and herds.respawns.has(str(id)))
		assert(game.inventory.preference("beast_counts",{}).get(str(row[1]))==1)
		assert(game.activities.results(game).any(func(line): return line.contains(Beast.SPECIES[row[1]][0])))
	# Replay a network update with an active telegraph, then a shorter
	# idle update. Local actors must neither lose nor retain stale warnings.
	var start:=game.player.position+Vector3.FORWARD*5.
	var pose: Array=[start,0.,100,Beast.Fauna.DRAGON,20,start,0.,0.]
	var cast:=pose+[.75,start,game.player.position,false,true]
	game.activities._receive_snapshot(game,"residents",{-900003:cast})
	var echo:=game.activities.animal(-900003)
	echo.follow_echo(.1)
	assert(echo.attack.visible and echo.attack.covers(game.player.position))
	game.activities._receive_snapshot(game,"residents",{-900003:pose})
	echo.follow_echo(.1)
	assert(not echo.attack.visible)
	game.activities._receive_snapshot(game,"residents",{})
	var store:=Game.Inventory.new(profile)
	assert(store.preference("boss_count",0)==3 and store.preference("practice_credits",0)==19)
	assert(store.preference("beast_counts",{}).size()==3)
	game.free()
	for file in [profile,store.path,profile.get_basename()+".estate.json"]: DirAccess.remove_absolute(file)
	print("ESTATE_BESTIARY_OK")
	quit()
