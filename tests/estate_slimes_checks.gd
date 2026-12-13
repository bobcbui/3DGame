extends SceneTree
## Spawn at the pinned habitats and exercise the same save and LAN paths as a hunt.
const Game := preload("res://games/princess/princess_session.gd")
const Beast := Game.Wildling
const Fauna := Beast.Fauna
const Herds := preload("res://games/princess/estate_herds.gd")
var profile := "user://estate-slimes-%s.json" % OS.get_process_id()
var game: Game

func _initialize() -> void:
	create_timer(150,true,false,true).timeout.connect(func(): quit(1))
	run.call_deferred()

func press(id: String) -> void:
	var button := game.hud._page_body.find_child(id,true,false) as Button
	assert(button and button.is_visible_in_tree(),id)
	if id.begins_with("Species"):
		var preview := button.find_children("*","TextureRect",true,false).front() as TextureRect
		assert(preview.texture.region == Rect2(Fauna.portrait_rect(int(id.trim_prefix("Species")))))
	button.pressed.emit()

func inspect_slime(actor: Beast, kind: int) -> void:
	assert(actor.kind == kind and actor.rig is Beast.SlimeRig)
	assert(actor.attack.move == Fauna.SPECIES[kind][5])
	for part in ["Body","Crown"]:
		var mesh := actor.visual.find_child(part,true,false) as MeshInstance3D
		var gel := mesh.material_override as ShaderMaterial
		assert(gel.shader == Beast.SlimeRig.GEL)
		assert(gel.get_shader_parameter("family") == kind-Fauna.DEW_SLIME)
		assert(gel.get_shader_parameter("crown") == (part=="Crown"))
	actor.rig.pose(PI/2.,2.,false)
	var size := float(Fauna.SPECIES[kind][3])
	assert(actor.visual.scale.y > size and actor.rig.hop(PI/2.,2.) > 0.)
	actor.rig.pose(PI/2.,0.,true)
	assert(actor.visual.scale.y < size and actor.visual.scale.x > size)
	assert(is_equal_approx(actor.visual.transform.basis.determinant(),size*size*size))
	actor.rig.pose(0.,0.,false)

func photograph(actor: Beast) -> void:
	assert(DirAccess.make_dir_recursive_absolute("res://build") == OK)
	game.set_physics_process(false)
	var camera := game.camera.global_transform
	var fov := game.camera.fov
	var size := float(Fauna.SPECIES[actor.kind][3])
	game.camera.global_position = actor.position + actor.basis * Vector3(.73,1.09,2.58)*size
	game.camera.look_at(actor.position+Vector3.UP*.73*size)
	game.camera.fov = 46.
	for hour in [13.,23.]:
		game.estate.clock.follow_host(hour)
		game._update_daylight(0.,true)
		for i in 2: await RenderingServer.frame_post_draw
		var photo := game.viewport.get_texture().get_image()
		var path := "res://build/estate-slime-%d-%02d.png" % [actor.kind,int(hour)]
		assert(photo.save_png(path)==OK)
	game.estate.clock.follow_host(13.8)
	game._update_daylight(0.,true)
	game.camera.global_transform = camera
	game.camera.fov = fov
	game.set_physics_process(true)

func run() -> void:
	assert(Game.Profile.write(Game.Profile.defaults(),profile) == OK)
	game = preload("res://games/princess/game.tscn").instantiate()
	game.profile_path = profile
	root.add_child(game)
	if not game.initial_content_built:
		await game.initial_content_ready
	for i in 18: await physics_frame
	game._focused = true
	game._sync_lock()
	game.estate.clock.follow_host(13.8)
	var herds := game.activities.herds
	for key: int in Herds.COLONIES:
		var site: Vector2 = Herds.COLONIES[key][0]
		var kind: int = Herds.COLONIES[key][1]
		var zone := Herds.Geo.biome(site)
		assert(Herds.valid_site(site) and zone == kind-Fauna.DEW_SLIME)
		game._show("quest")
		press("OpenBestiary")
		press("Region%d"%zone)
		press("Species%d"%kind)
		assert(game._page=="" and game.hud._waypoints[0]==site)
		game._walk_to(game.estate.ground(site+Vector2(0,9))+Vector3.UP*.06)
		herds.scan_left = 0.
		for i in 17: await physics_frame
		var id := -(key*8)
		var actor := game.activities.animal(id)
		assert(is_instance_valid(actor) and actor.is_visible_in_tree())
		inspect_slime(actor,kind)
		assert(absf(actor.position.y-actor.home.y)<1.)
		if DisplayServer.get_name()!="headless": await photograph(actor)
		var level := actor.level
		actor.participants[game.inventory.player_id()] = "hunter"
		game.activities._settle_animal(game,id)
		assert(not herds.live.has(id) and herds.respawns.has(str(id)))
		var start := game.player.position+Vector3.FORWARD*4.
		var pose: Array = [start,0.,36,kind,level,start,2.,0.]
		var cast := pose+[.52,start,game.player.position,false,false]
		game.activities._receive_snapshot(game,"residents",{id:cast})
		var echo := game.activities.animal(id)
		echo.follow_echo(.05)
		assert(echo.attack.visible and echo.rig is Beast.SlimeRig)
		game.activities._receive_snapshot(game,"residents",{id:pose})
		echo.follow_echo(.05)
		assert(not echo.attack.visible and echo.visual.position.y>0.)
		game.activities._receive_snapshot(game,"residents",{})
		print("FOUND ",Fauna.SPECIES[kind][0]," ",site)
	var store := Game.Inventory.new(profile)
	for kind in [Fauna.DEW_SLIME,Fauna.TIDE_SLIME,Fauna.EMBER_SLIME]:
		assert(store.preference("beast_counts",{}).get(str(kind))==1)
	assert(store.preference("boss_count",0)==0)
	game.free()
	for file in [profile,store.path,profile.get_basename()+".estate.json"]: DirAccess.remove_absolute(file)
	print("ESTATE_SLIMES_OK")
	quit()
