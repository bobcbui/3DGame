extends SceneTree
const Game := preload("res://games/princess/princess_session.gd")
var game: Game
var file := "user://sandbox-%d.json" % OS.get_process_id()

func _initialize() -> void:
	create_timer(100,true,false,true).timeout.connect(func(): quit(1))
	run.call_deferred()

func start() -> void:
	game = preload("res://games/princess/game.tscn").instantiate()
	game.profile_path = file
	root.add_child(game)
	if not game.initial_content_built:
		await game.initial_content_ready
	for i in 10: await physics_frame
	game._focused = true
	game._sync_lock()

func key(code: Key) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = true
	game._input(e)

func release_skill(code:Key) -> void:
	var up:=InputEventKey.new()
	up.physical_keycode=code
	game._input(up)
	assert(game.combat.held_slot<0)

func tap_skill(code:Key) -> void:
	key(code)
	release_skill(code)

func click(which: MouseButton) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = which
	e.pressed = true
	game._input(e)
	game.sandbox.tick(.6)
	e.pressed = false
	game._input(e)

func run() -> void:
	assert(Game.Profile.write(Game.Profile.defaults(),file)==OK)
	await start()
	var s := game.sandbox
	assert(game.hud.build_requested.get_connections().size()>0)
	key(KEY_U)
	assert(game._page=="craft")
	game.hud.recipe_requested.emit("plank")
	assert(s.craft.count("plank")==4)
	key(KEY_U)
	var was_stowed := game.holstered
	var original_bone := game.weapon_hand.bone_name
	key(KEY_N)
	key(KEY_9)
	assert(s.active and s.index==8 and game.holstered)
	click(MOUSE_BUTTON_WHEEL_DOWN)
	assert(s.index==0)
	key(KEY_I)
	game.hud.slot_assigned.emit(7,"plank")
	key(KEY_I)
	var tree := game.estate.ground(Vector2(-137,182))
	game.estate.stream.follow(Vector2(-137,182),true,true)
	game._walk_to(tree+Vector3(0,.12,2.4))
	for i in 5: await physics_frame
	game.indoors = false
	key(KEY_3)
	game.camera.global_position = tree+Vector3(0,1.5,4)
	game.camera.look_at(tree+Vector3.UP)
	assert(s.target().has("id"))
	click(MOUSE_BUTTON_LEFT)
	assert(not s.drops.is_empty())
	key(KEY_F)
	assert(s.drops.is_empty() and s.craft.count("wood")>7)
	var point := Vector2.ZERO
	for x in range(-150,-110):
		var test := Vector2(x+.5,185.5)
		if s.allowed(test) and not s.timber.rooted(test):
			point = test
			break
	assert(point!=Vector2.ZERO)
	var at := game.estate.ground(point)
	game._walk_to(at+Vector3(0,.15,2))
	for i in 5: await physics_frame
	game.camera.global_position = at+Vector3(0,2.5,.2)
	game.camera.look_at(at)
	key(KEY_2)
	var hit := s.target()
	print("ground ",hit)
	assert(hit.has("cell"))
	click(MOUSE_BUTTON_LEFT)
	assert(s.vox.at(hit.cell)=="")
	key(KEY_F)
	assert(s.craft.count("soil")==1)
	for i in 3: await physics_frame
	game.camera.global_position = at+Vector3(0,2.5,.2)
	game.camera.look_at(at)
	key(KEY_8)
	click(MOUSE_BUTTON_RIGHT)
	assert(s.vox.at(hit.cell)=="plank" and s.craft.count("plank")==3)
	key(KEY_N)
	assert(not s.active and game.holstered==was_stowed and game.weapon_hand.bone_name==original_bone)
	key(KEY_Z)
	var other_bone := game.weapon_hand.bone_name
	assert(game.holstered!=was_stowed and other_bone!=original_bone)
	key(KEY_N)
	assert(s.active and game.holstered)
	key(KEY_N)
	assert(not s.active and game.holstered!=was_stowed and game.weapon_hand.bone_name==other_bone)
	game.free()
	await start()
	assert(game.sandbox.vox.at(hit.cell)=="plank")
	assert(game.sandbox.craft.count("plank")==3 and game.sandbox.craft.hotbar()[7]=="plank")
	assert(game.sandbox.timber.data().removed.size()==1)
	s = game.sandbox
	game._walk_to(at+Vector3(0,.15,2))
	for i in 5: await physics_frame
	key(KEY_N)
	key(KEY_2)
	for depth in 3:
		game.camera.global_position = at+Vector3(0,2.5,.04)
		game.camera.look_at(at)
		assert(s.target().cell==hit.cell+Vector3i.DOWN*depth)
		click(MOUSE_BUTTON_LEFT)
		for i in 3: await physics_frame
	assert(s.vox.at(hit.cell+Vector3i.DOWN*2)=="")
	game._walk_to(at+Vector3.DOWN*1.4)
	key(KEY_F)
	assert(s.craft.count("stone")==1 and s.craft.count("plank")==4)
	assert(s.in_mine())
	key(KEY_T)
	assert(not s.in_mine())
	var path := game.inventory.path
	game.free()
	for p in [file,path,file.get_basename()+".estate.json"]: DirAccess.remove_absolute(p)
	print("ESTATE_SANDBOX_OK")
	quit()
