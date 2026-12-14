extends "res://tests/estate_sandbox_checks.gd"

func release_hud(index:int,point:Vector2) -> void:
	var up:=InputEventMouseButton.new()
	up.button_index=MOUSE_BUTTON_LEFT
	up.position=point
	game._input(up)
	game.hud._skills[index].button_up.emit()
	assert(game.combat.held_slot<0)

func extra(slot:int) -> void:
	var e:=InputEventKey.new()
	e.physical_keycode=[KEY_5,KEY_R,KEY_T][slot]
	e.pressed=true
	game._input(e)
	assert(game._zone and game._zone.slot==10+slot and game._zone.trigger==e.physical_keycode)
	assert(game.combat.remaining(10+slot)==0.)
	var move:=InputEventMouseMotion.new()
	move.position=game.get_viewport().get_visible_rect().size*Vector2(.61,.42)
	game._input(move)
	await frames(4)
	assert(game._zone.visible)
	var zone:=game._zone
	assert(zone.covers(zone.origin+zone.heading*zone.reach*.5) if zone.shape in [zone.Shape.FAN,zone.Shape.LINE] else zone.covers(zone.point))
	assert(not zone.covers(zone.origin-zone.heading*80.))
	await capture("zone-%s-%d"%[game._gear_id(),slot])
	var cancel:=InputEventMouseButton.new()
	cancel.button_index=MOUSE_BUTTON_RIGHT
	cancel.pressed=true
	game._input(cancel)
	assert(not game._zone and game.combat.remaining(10+slot)==0.)
	cancel.pressed=false
	game._input(cancel)
	var index:=Game.Combat.BAR_ORDER.find(10+slot)
	assert(index>=0 and Game.Combat.SKILL_KEYS[index]==e.physical_keycode)
	game.hud._skills[index].button_down.emit()
	assert(game._zone and game._zone.trigger==KEY_NONE and game._zone.slot==10+slot)
	cancel.pressed=true
	game._input(cancel)
	cancel.pressed=false
	game._input(cancel)
	release_hud(index,move.position)
	assert(not game._zone and game.combat.remaining(10+slot)==0.)
	e.pressed=false
	game._input(e)
	assert(game.combat.remaining(10+slot)==0.)
	e.pressed=true
	game._input(e)
	game._input(move)
	e.pressed=false
	game._input(e)
	assert(not game._zone)
	assert(game.combat.active_skill==10+slot and game.combat.remaining(10+slot)>0.)

func frames(count:int) -> void:
	for i in count: await physics_frame

func capture(label:String) -> void:
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_jpg("res://build/space-skillbar-qa/"+label+".jpg",.95)==OK)

func run() -> void:
	assert(Game.Profile.write(Game.Profile.defaults(),file)==OK)
	await start()
	DirAccess.make_dir_recursive_absolute("res://build/space-skillbar-qa")
	game.estate.clock.follow_host(16.)
	var field:=game.estate.ground(Vector2(-62,-590))+Vector3.UP*.08
	game._walk_to(field)
	await frames(18)
	var credits:=game.armory.credits()
	for weapon in 3:
		key([KEY_F1,KEY_F2,KEY_F3][weapon])
		game._walk_to(field)
		game.pitch=-.07
		game._update_camera(1.)
		game.combat.clear()
		await frames(5)
		tap_skill(KEY_E)
		assert(game.combat.remaining(0)>0 and not game.combat.automatic and game.combat.target==null)
		await frames(6)
		await capture("free-"+game._gear_id())
		await frames(49)
		assert(game.combat.remaining(0)==0.)
		var empty:=root.get_visible_rect().size*Vector2(.7,.32)
		var hover:=InputEventMouseMotion.new()
		hover.position=empty
		hover.global_position=empty
		root.push_input(hover,true)
		var press:=InputEventMouseButton.new()
		press.button_index=MOUSE_BUTTON_LEFT
		press.position=empty
		press.pressed=true
		game._input(press)
		assert(game._orbit_button==MOUSE_BUTTON_LEFT)
		press.pressed=false
		game._input(press)
		assert(game._orbit_button==0 and game.combat.target==null and not game.combat.automatic)
		if weapon==Game.Weapon.BOW:
			assert(game.combat.remaining(0)==0. and game.combat.queued_slot<0)
		else:
			assert(game.combat.remaining(0)>0.)
		await frames(23)
		if weapon==Game.Weapon.BOW: assert(game.combat.remaining(0)==0.)
		game.pitch=.37
		game._update_camera(1.)
		for slot in 3:
			await extra(slot)
			assert(game.combat.target==null)
			await frames(7)
			await capture("extra-%s-%d"%[game._gear_id(),slot])
			await frames(30)
		assert(game.armory.credits()==credits)
		print("FREE_CAST ",game._gear_id())
	await frames(30)
	var plate:Node3D=game.estate.targets[1]
	var point:=plate.global_position+Vector3.BACK*8.
	game._walk_to(game.estate.ground(Vector2(point.x,point.z))+Vector3.UP*.06)
	await frames(14)
	var wall:=StaticBody3D.new()
	var shape:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=Vector3(5.,5.,.25)
	shape.shape=box
	wall.add_child(shape)
	game.estate.outside.add_child(wall)
	wall.global_position=plate.global_position+Vector3.BACK*3.
	await frames(3)
	game.combat.cast(game,0,true,plate.global_position)
	assert(game.combat.remaining(0)>0 and game.armory.credits()==credits)
	var ground:=game.estate.ground(Vector2(point.x,point.z-8.))
	var mouse:=InputEventMouseMotion.new()
	mouse.position=game.camera.unproject_position(ground)*game.get_viewport().get_visible_rect().size/Vector2(game.viewport.size)
	key(KEY_4)
	game._input(mouse)
	await frames(3)
	game._input(mouse)
	game._zone.refresh(game)
	assert(game._zone and not game._zone.allowed)
	var up:=InputEventKey.new()
	up.physical_keycode=KEY_4
	game._input(up)
	assert(not game._zone and game.combat.remaining(4)==0. and game.armory.credits()==credits)
	wall.queue_free()
	await frames(44)
	game.combat.cast(game,0,true,plate.global_position)
	assert(game.armory.credits()>credits)
	await frames(96)
	var before:=game.armory.credits()
	var index:=Game.Combat.BAR_ORDER.find(4)
	game.hud._skills[index].button_down.emit()
	game._input(mouse)
	await frames(3)
	assert(game._zone and game._zone.slot==4 and game._zone.allowed and game._zone.covers(plate.global_position))
	assert(game.armory.credits()==before and game.combat.remaining(4)==0.)
	release_hud(index,mouse.position)
	assert(not game._zone and game.combat.remaining(4)>0. and game.armory.credits()>before)
	await frames(90)
	assert(game.estate.outside.find_children("SpellLight*","MeshInstance3D",false,false).is_empty())
	game.free()
	print("ESTATE_FREE_CAST_OK")
	quit()
