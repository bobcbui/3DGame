extends "res://tests/estate_sandbox_checks.gd"

const ID := -91873
const AT:=Vector2(-62,-590)
const QA:="res://build/space-effects/"

func frames(count:int) -> void:
	for i in count: await physics_frame

func snapshot(label:String) -> void:
	if DisplayServer.get_name()=="headless": return
	game._refresh()
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_jpg(QA+label+".jpg",.96)==OK)

func place_mouse(point:Vector2) -> void:
	var m:=InputEventMouseMotion.new()
	m.position=point
	m.global_position=point
	root.push_input(m,true)
	if DisplayServer.get_name()!="headless":
		assert(Input.get_current_cursor_shape()==Input.CURSOR_POINTING_HAND,"cursor %s over %s"%[Input.get_current_cursor_shape(),root.gui_get_hovered_control()])

func run() -> void:
	assert(Game.Profile.write(Game.Profile.defaults(),file)==OK)
	await start()
	assert(DirAccess.make_dir_recursive_absolute(QA)==OK)
	game._walk_to(game.estate.ground(AT)+Vector3.UP*.08)
	game.estate.clock.follow_host(16.7)
	game.pitch=.275
	game._update_camera(1.)
	await frames(18)
	key(KEY_F2)
	place_mouse(root.get_visible_rect().size*Vector2(.35,.4))
	place_mouse(game.hud._skills[0].get_global_rect().get_center())
	key(KEY_M)
	place_mouse(root.get_visible_rect().get_center())
	key(KEY_M)
	game.set_physics_process(false)
	var aim:=game.estate.ground(AT+Vector2(2.65,-6.8))
	var beast:=game.activities._spawn_wolf(game,ID,aim,5,8)
	beast.rotation.y=-.38
	var pointer:=game.camera.unproject_position(aim)*root.get_visible_rect().size/Vector2(game.viewport.size)
	game.combat.target=beast
	var legacy:=InputEventKey.new()
	legacy.physical_keycode=KEY_7
	legacy.ctrl_pressed=true
	legacy.pressed=true
	game._input(legacy)
	assert(game.activities.marks.active.is_empty())
	key(KEY_G)
	assert(game.activities.marks.active[game.inventory.player_id()].animal==ID)
	game.combat.clear()
	key(KEY_7)
	assert(game.combat.target==beast)
	game.activities.marks.apply(game,{})
	var initial:=beast.health
	key(KEY_3)
	place_mouse(pointer)
	assert(game._zone)
	var cancel:=InputEventMouseButton.new()
	cancel.button_index=MOUSE_BUTTON_RIGHT
	cancel.pressed=true
	game._input(cancel)
	var up:=InputEventKey.new()
	up.physical_keycode=KEY_3
	game._input(up)
	assert(not game._zone and game.combat.remaining(3)==0 and beast.burn_left==0. and beast.health==initial)
	assert(not game.estate.outside.has_node("FireBloom"))
	key(KEY_3)
	place_mouse(pointer)
	game._zone.refresh(game)
	assert(game._zone.allowed and game._zone.covers(aim))
	game._input(up)
	assert(game.combat.remaining(3)==12. and beast.health==initial-65)
	assert(beast.burn_left==3. and beast.has_node("BurnEmbers"))
	assert(game.estate.outside.has_node("FireBloom"))
	var hit_hp:=beast.health
	print("FIRE_IMPACT ",initial," -> ",hit_hp)
	await frames(17)
	await snapshot("impact")
	await frames(36)
	await snapshot("embers")
	key(KEY_F3)
	for tick in 3:
		for i in 60:
			game.activities._advance_animal(game,ID,1./60.)
			game.combat.tick(game,1./60.)
			if tick<2: await physics_frame
		assert(beast.health==hit_hp-(tick+1)*8)
		if tick==0: await snapshot("after-swap")
	await frames(29)
	assert(beast.burn_left==0 and not beast.has_node("BurnEmbers"))
	assert(not game.estate.outside.has_node("FireBloom"))
	game.activities._advance_animal(game,ID,1.)
	assert(beast.health==hit_hp-24)
	# A refresh replaces the previous damage and the last tick can finish a hunt.
	beast.health=8
	beast.ignite(20)
	game.activities._advance_animal(game,ID,.6)
	beast.ignite(65)
	game.activities._advance_animal(game,ID,.5)
	assert(beast.health==8 and beast.burn_left==2.5)
	game.activities._advance_animal(game,ID,.5)
	assert(game.activities.animal(ID)==null and game.activities.herds.respawns.has(str(ID)))
	var boss:=game.activities._spawn_wolf(game,922,aim,6)
	boss.health=ceili(boss.maximum*.5)+2
	boss.ignite(65)
	game.activities._advance_animal(game,922,1.)
	assert(game.outings.runes.blocked(922) and boss.burn_left==0.)
	game.activities._advance_animal(game,922,3.)
	assert(boss.health==ceili(boss.maximum*.5))
	var echo_id:=-91874
	var pose:=[aim,0.,70,5,8,aim,1.,0.]
	game.activities._receive_snapshot(game,"residents",{echo_id:pose+[{"burn":1.5}]})
	var echo:=game.activities.animal(echo_id)
	assert(echo.burn_left==1.5 and echo.has_node("BurnEmbers"))
	game.activities._receive_snapshot(game,"residents",{echo_id:pose})
	assert(echo.burn_left==0.)
	game.activities._receive_snapshot(game,"residents",{})
	game.free()
	assert(root.get_node("GameCursor")._hand_users==0)
	print("ESTATE_SPELL_FIRE_OK")
	quit()
