extends "res://tests/estate_sandbox_checks.gd"

func hover_at(point:Vector2) -> void:
	var motion:=InputEventMouseMotion.new()
	motion.position=point
	motion.global_position=point
	root.push_input(motion,true)
	if DisplayServer.get_name()!="headless":
		assert(Input.get_current_cursor_shape()==Input.CURSOR_POINTING_HAND,"Expected hand at %s, over %s, got %d"%[point,root.gui_get_hovered_control(),Input.get_current_cursor_shape()])

func world_click(point:Vector2,button:MouseButton,twice:=false) -> void:
	hover_at(point)
	var event:=InputEventMouseButton.new()
	event.button_index=button
	event.position=point
	event.double_click=twice
	event.pressed=true
	game._input(event)
	assert(game._orbit_button==button)
	event.pressed=false
	game._input(event)
	assert(game._orbit_button==0 and not game._camera_grabbed)

func check_bow_selection(point:Vector2,node:Node3D) -> void:
	var empty:=root.get_visible_rect().size*Vector2(.36,.26)
	var combat:=game.combat
	var before:=game.armory.credits()
	assert(combat.equipped==Game.Weapon.BOW and combat.remaining(0)==0.)
	# Clear the previous selection between clicks. A no-op on double or
	# right click must not pass just because the target was already selected.
	for button:MouseButton in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		world_click(empty,button)
		assert(combat.target==null and not combat.automatic and combat.remaining(0)==0.)
		world_click(point,button,button==MOUSE_BUTTON_LEFT)
		await physics_frame
		assert(combat.target==node and not combat.automatic and combat.queued_slot<0 and combat.held_slot<0)
		assert(combat.remaining(0)==0. and combat._swing==0. and game.armory.credits()==before)

func check_pointer(button: MouseButton) -> void:
	var start_angle := Vector2(game.yaw,game.pitch)
	var mode := Input.mouse_mode
	var click_event := InputEventMouseButton.new()
	click_event.button_index = button
	click_event.position = root.get_visible_rect().size*Vector2(.39,.32)
	hover_at(click_event.position)
	click_event.pressed = true
	game._input(click_event)
	assert(game._orbit_button==button and not game._camera_grabbed and Input.mouse_mode==mode)
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(3,3)
	motion.position = click_event.position+motion.relative
	game._input(motion)
	click_event.pressed = false
	game._input(click_event)
	assert(Vector2(game.yaw,game.pitch)==start_angle and game._page.is_empty() and Input.mouse_mode==mode)
	click_event.pressed = true
	game._input(click_event)
	motion.position.x += 24
	game._input(motion)
	assert(game.yaw!=start_angle.x)
	if button==MOUSE_BUTTON_LEFT:
		assert(not game._camera_grabbed and Input.mouse_mode==mode)
		var angle := Vector2(game.yaw,game.pitch)
		motion.screen_relative = Vector2(-400,180)
		game._input(motion)
		assert(Vector2(game.yaw,game.pitch)==angle)
		for step in [2,4,6]:
			motion.position.x = click_event.position.x+27+step
			game._input(motion)
			assert(is_equal_approx(game.yaw,angle.x-step*.0034*game._sensitivity))
			assert(is_equal_approx(game.pitch,angle.y) and Input.mouse_mode==mode)
	else:
		assert(game._camera_grabbed)
	click_event.pressed = false
	game._input(click_event)
	assert(not game._camera_grabbed and game._orbit_button==0 and Input.mouse_mode==mode)
	hover_at(motion.position)

func check_drag_turn() -> void:
	var press:=InputEventMouseButton.new()
	press.button_index=MOUSE_BUTTON_RIGHT
	press.position=root.get_visible_rect().size*Vector2(.4,.36)
	hover_at(press.position)
	game.character.rotation.y=game.yaw
	var initial:=game.character.rotation.y
	press.pressed=true
	game._input(press)
	var m:=InputEventMouseMotion.new()
	m.relative=Vector2(17.,0.)
	m.position=press.position+m.relative
	game._input(m)
	assert(game._dragged and game._camera_grabbed)
	var jump:=absf(angle_difference(initial,game.character.rotation.y))
	var peak:=0.
	var last:=game.character.rotation.y
	for i in 20:
		await physics_frame
		peak=maxf(peak,absf(angle_difference(last,game.character.rotation.y)))
		last=game.character.rotation.y
	var error:=absf(angle_difference(last,game.yaw+PI))
	assert(game._steer_with_camera() and not game._face_movement())
	press.pressed=false
	game._input(press)
	print("RIGHT_DRAG jump=%.2f peak=%.2f final_error=%.2f"%[rad_to_deg(jump),rad_to_deg(peak),rad_to_deg(error)])
	assert(jump<.001 and peak>0. and peak<=game.CAMERA_TURN_SPEED/60.+.001)
	assert(error<.001 and not game._camera_grabbed and not game._steer_with_camera())
	# The preceding short right click can still be holding a 0.34 s cast.
	print("RIGHT_RELEASE aim_remaining=",game.combat.aim_left)
	assert(game._face_movement()==(game.combat.aim_left<=0.))
	for i in 4: await physics_frame
	assert(game._face_movement())

func capture(filename:String) -> void:
	if DisplayServer.get_name()=="headless" or OS.get_cmdline_user_args().is_empty(): return
	for i in 5: await RenderingServer.frame_post_draw
	var path:=OS.get_cmdline_user_args()[0].path_join(filename+".jpg")
	assert(root.get_texture().get_image().save_jpg(path,.96)==OK)

func check_items() -> void:
	var craft:=game.sandbox.craft
	game.health=10
	key(KEY_X)
	assert(game.health==10 and not game.mounted and game._page.is_empty())
	assert(craft.apply({"fruit":2,"bread":2,"pie":1}))
	game.health=100
	game.combat.endurance=100.
	key(KEY_X)
	key(KEY_C)
	assert(craft.count("fruit")==2 and craft.count("bread")==2 and not game._crouched)
	game.health=10
	game.combat.endurance=5.
	for ctrl in [false,true]:
		var ignored:=InputEventKey.new()
		ignored.physical_keycode=KEY_X
		ignored.pressed=true
		ignored.ctrl_pressed=ctrl
		ignored.echo=not ctrl
		game._input(ignored)
	assert(craft.count("fruit")==2)
	key(KEY_X)
	assert(game.health==30 and game.combat.endurance==35. and game.hud._quick_items[0].amount==1)
	key(KEY_C)
	assert(game.health==66 and game.combat.endurance==65. and game.hud._quick_items[1].amount==1)
	assert(not game._crouched and not game.mounted and not game.sandbox.active)
	game.hud._quick_items[1].pressed.emit()
	assert(game.health==100 and game.combat.endurance==95. and craft.count("bread")==0)
	assert(craft.quick_items()==["fruit","bread"])
	key(KEY_C)
	assert(craft.count("pie")==1 and game.hud._quick_items[1].amount==0)
	key(KEY_I)
	key(KEY_X)
	assert(craft.count("fruit")==1)
	var pick:=game.hud._page_body.find_child("QuickChoiceX",true,false) as OptionButton
	pick.item_selected.emit(2)
	assert(craft.quick_items()==["pie","bread"] and craft.count("pie")==1)
	pick=game.hud._page_body.find_child("QuickChoiceC",true,false) as OptionButton
	pick.item_selected.emit(0)
	assert(craft.quick_items()==["pie","fruit"])
	assert(game.hud._quick_items[0].item=="pie" and game.hud._quick_items[1].item=="fruit")
	await capture("bag")
	key(KEY_ESCAPE)
	key(KEY_F3)
	key(KEY_T)
	assert(game._zone and game._zone.slot==12 and game.hud._skills[2].aiming)
	key(KEY_X)
	assert(game._zone and craft.count("pie")==1)
	click(MOUSE_BUTTON_RIGHT)
	release_skill(KEY_T)
	assert(not game._zone and game.combat.remaining(12)==0. and not game.hud._skills[2].aiming)
	key(KEY_T)
	assert(game._zone)
	key(KEY_Q)
	release_skill(KEY_T)
	assert(not game._zone and game.combat.equipped==Game.Weapon.SWORD and not game.hud._skills[2].aiming)
	assert(game.combat.cooldowns[Game.Weapon.BOW][12]==0.)
	for frame in 60: await physics_frame
	await capture("bar")
	for name in ["staff-bar","bow-bar"]:
		key(KEY_Q)
		await capture(name)
	key(KEY_Q)

func check_loadout() -> void:
	var combat:=game.combat
	key(KEY_H)
	var body:=game.hud._page_body
	var fixed:=body.find_child("SkillChoiceE",true,false) as Button
	assert(fixed.disabled)
	game._assign_skill(0,5)
	assert(combat.bar_order==Game.Combat.BAR_ORDER)
	assert(body.find_child("SkillPool",true,false).get_child_count()==12)
	assert(not body.find_child("SkillPick0",true,false))
	for slot in range(1,13):
		var candidate:=body.find_child("SkillPick"+str(slot),true,false) as Button
		assert(candidate.mouse_default_cursor_shape==Control.CURSOR_POINTING_HAND)
		assert(candidate.tooltip_text.begins_with(combat.skill(slot)[0]) and "冷却" in candidate.tooltip_text)
	await capture("skills")
	body.find_child("SkillChoice5",true,false).pressed.emit()
	assert(body.find_child("SkillPick10",true,false).disabled)
	assert(combat.bar_order==Game.Combat.BAR_ORDER)
	body.find_child("SkillPick11",true,false).pressed.emit()
	assert(combat.bar_order[7]==11 and combat.bar_order[1]==10)
	assert(body.find_child("SkillPick11",true,false).disabled)
	body.find_child("SkillTab2",true,false).pressed.emit()
	assert(game.hud.browse_slot==2 and combat.equipped==Game.Weapon.SWORD)
	assert(body.find_child("SkillPick11",true,false).tooltip_text.begins_with(Game.Combat.skill_for(2,11)[0]))
	body.find_child("SkillPick5",true,false).pressed.emit()
	assert(combat.bar_order[7]==5 and not combat.bar_order.has(11))
	assert(body.find_child("SkillPick5",true,false).disabled)
	assert(not body.find_child("SkillPick11",true,false).disabled)
	await capture("skills-support")
	var loaded:=Game.Combat.new()
	loaded.load_bar(game.inventory.preference(Game.Combat.BAR_SETTING,[]))
	assert(loaded.bar_order==combat.bar_order)
	loaded.load_bar([0,11,11,1,2,3,4,10])
	assert(loaded.bar_order==Game.Combat.BAR_ORDER)
	body.find_child("ResetSkills",true,false).pressed.emit()
	assert(combat.bar_order==Game.Combat.BAR_ORDER and body.find_child("ResetSkills",true,false).disabled)
	key(KEY_ESCAPE)

func run() -> void:
	assert(Game.Profile.write(Game.Profile.defaults(),file)==OK)
	await start()
	assert(game._gear_id()=="sword" and game.hud._skills.size()==8)
	for code in [KEY_H,KEY_O,KEY_I,KEY_U,KEY_K,KEY_F11,KEY_M,KEY_MINUS]:
		key(code)
		assert(game._page==game.QUICK_PAGES[code])
		if code==KEY_M: hover_at(root.get_visible_rect().get_center())
		key(KEY_ESCAPE)
	for i in 3:
		var prev:=game.hud._skills[0].art
		key(KEY_Q)
		assert(game.combat.equipped==(i+1)%3)
		assert(prev!=game.hud._skills[0].art and not game._zone)
		assert(game.weapon_hand.get_meta("item_id")==game._gear_id())
	game._walk_to(game.estate.ground(Game.Estate.RANGE_SITE+Vector2(0,2.8))+Vector3.UP*.1)
	for i in 10: await physics_frame
	assert(not game.indoors)
	check_pointer(MOUSE_BUTTON_LEFT)
	check_pointer(MOUSE_BUTTON_LEFT)
	check_pointer(MOUSE_BUTTON_RIGHT)
	await check_drag_turn()
	key(KEY_F5)
	assert(game.building)
	check_pointer(MOUSE_BUTTON_RIGHT)
	key(KEY_F5)
	assert(not game.building)
	assert(game.world_cursor.mouse_default_cursor_shape==Control.CURSOR_POINTING_HAND)
	assert(game.viewport.get_parent().mouse_default_cursor_shape==Control.CURSOR_POINTING_HAND)
	assert(game.hud.chart.mouse_default_cursor_shape==Control.CURSOR_POINTING_HAND)
	var keys:="ERT12345"
	assert(game.hud._skills.size()==keys.length() and game.hud._quick_items.size()==2)
	for i in keys.length():
		var action:=game.hud._skills[i]
		assert(action.key_label==keys[i] and action.art and action.text.is_empty())
		assert(action.tooltip_text.begins_with(keys[i]+" · "+game.combat.skill(Game.Combat.BAR_ORDER[i])[0]))
		assert(action.mouse_default_cursor_shape==Control.CURSOR_POINTING_HAND)
		hover_at(action.get_global_rect().get_center())
	assert("普攻" in game.hud._skills[0].tooltip_text)
	for i in 2:
		var food:=game.hud._quick_items[i]
		assert(food.tooltip_text.begins_with("XC"[i]) and food.amount==0)
		assert(food.mouse_default_cursor_shape==Control.CURSOR_POINTING_HAND)
		hover_at(food.get_global_rect().get_center())
	var before_keys:=game.combat.cooldowns.duplicate(true)
	var before_support:=game.combat.shared.duplicate()
	for code in [KEY_COMMA,KEY_PERIOD,KEY_SLASH,KEY_6]:
		key(code)
	for code in [KEY_1,KEY_2,KEY_3,KEY_Q,KEY_R,KEY_T]:
		var legacy:=InputEventKey.new()
		legacy.physical_keycode=code
		legacy.ctrl_pressed=true
		legacy.pressed=true
		game._input(legacy)
		legacy.pressed=false
		game._input(legacy)
	assert(not game._zone and game._page.is_empty() and game.combat.equipped==Game.Weapon.SWORD)
	assert(game.combat.cooldowns==before_keys and game.combat.shared==before_support)
	for button in game.hud._skills+game.hud._quick_items:
		assert(not button.tooltip_text.contains("Ctrl"))
	await check_items()
	await check_loadout()
	key(KEY_8)
	assert(game._auto_run)
	key(KEY_W)
	assert(not game._auto_run)
	key(KEY_F2)
	key(KEY_TAB)
	assert(is_instance_valid(game.combat.target))
	var first := game.combat.target
	key(KEY_TAB)
	assert(first!=game.combat.target)
	var reverse := InputEventKey.new()
	reverse.pressed = true
	reverse.physical_keycode = KEY_TAB
	reverse.shift_pressed = true
	game._input(reverse)
	assert(first==game.combat.target)
	key(KEY_ESCAPE)
	assert(not game.combat.target and game._page=="")
	game.health=20
	game._assign_skill(7,5)
	tap_skill(KEY_5)
	assert(game.health==65 and game.combat.shared[0]>0)
	tap_skill(KEY_5)
	assert(game.health==65)
	game._assign_skill(2,6)
	game._assign_skill(1,7)
	tap_skill(KEY_T)
	tap_skill(KEY_R)
	assert(not game._auto_run)
	assert(game.combat.haste>0 and game.combat.guard>0)
	key(KEY_V)
	assert(game.combat.endurance<100)
	for i in 21: await physics_frame
	game._assign_skill(3,8)
	game.hud._skills[3].button_down.emit()
	var release:=InputEventMouseButton.new()
	release.button_index=MOUSE_BUTTON_LEFT
	release.position=game.hud._skills[3].get_global_rect().get_center()
	game._input(release)
	game.hud._skills[3].button_up.emit()
	assert(game.combat.held_slot<0)
	assert(game.combat.endurance==100 and game.combat.remaining(0)==0)
	game._assign_skill(7,9)
	tap_skill(KEY_5)
	assert(game.combat.resonance>0)
	game.hud.bar_reset.emit()
	assert(game.combat.bar_order==Game.Combat.BAR_ORDER and game.combat.shared[0]>0)
	for slot in 3:
		if slot==2: await create_timer(Game.Estate.Target.RESET_SECONDS+.1).timeout
		key([KEY_F1,KEY_F2,KEY_F3][slot])
		var node: Node3D = game.estate.sparring_post if slot==0 else game.estate.targets[1]
		var anchor := node.global_position+Vector3.BACK*(1.7 if slot==0 else 6.)
		game._walk_to(game.estate.ground(Vector2(anchor.x,anchor.z))+Vector3.UP*.05)
		for i in 6: await physics_frame
		game.combat.clear()
		game._refresh()
		assert(not game.hud.find_child("GameAimReticle",true,false))
		if slot==0:
			game.combat.target=node
		else:
			game.combat.clear()
			var pixel := game.camera.unproject_position(game.combat.aim_point(node))
			var point := pixel * game.get_viewport().get_visible_rect().size / Vector2(game.viewport.size)
			world_click(point,MOUSE_BUTTON_LEFT)
			assert(game.combat.target==node and not game.combat.automatic)
			assert(game.combat.remaining(0)==0.)
			if slot==Game.Weapon.BOW: await check_bow_selection(point,node)
		var before := game.armory.credits()
		for index in 5:
			if index==0 and slot==Game.Weapon.STAFF:
				var pixel := game.camera.unproject_position(game.combat.aim_point(node))
				world_click(pixel*game.get_viewport().get_visible_rect().size/Vector2(game.viewport.size),MOUSE_BUTTON_RIGHT)
				assert(game.combat.automatic)
			else:
				var code:Key=KEY_E if index==0 else KEY_1+index-1
				key(code)
				if game._zone:
					assert(game.combat.remaining(index)==0)
					var pointer:=InputEventMouseMotion.new()
					var at:=game.estate.ground(Vector2(node.global_position.x,node.global_position.z))
					pointer.position=game.camera.unproject_position(at)*game.get_viewport().get_visible_rect().size/Vector2(game.viewport.size)
					game._input(pointer)
				release_skill(code)
			assert(game.combat.remaining(index)>0,"%d/%d"%[slot,index])
			if index==0:
				assert(game.combat.automatic)
				if slot==Game.Weapon.BOW: assert(game.armory.credits()>before)
				tap_skill(KEY_E)
				assert(not game.combat.automatic)
			for i in 25: await physics_frame
		assert(game.armory.credits()>before)
		print("SKILL_SET ",slot," ",game._gear_id())
		if DisplayServer.get_name()!="headless":
			game._refresh()
			for i in 4: await RenderingServer.frame_post_draw
			var path := OS.get_cmdline_user_args()[0].path_join(game._gear_id()+".jpg")
			assert(root.get_texture().get_image().save_jpg(path,.95)==OK)
	key(KEY_N)
	assert(game.sandbox.active and not game.hud.find_child("GameAimReticle",true,false))
	assert(game.hud._slots.size()==9 and not game.hud._quick_items[0].is_visible_in_tree())
	key(KEY_X)
	assert(game.sandbox.craft.count("pie")==1)
	key(KEY_2)
	assert(game.sandbox.index==1)
	key(KEY_N)
	assert(game._gear_id()=="bow" and not game.sandbox.active and not game.hud.find_child("GameAimReticle",true,false))
	key(KEY_Z)
	assert(game.holstered)
	key(KEY_Z)
	assert(not game.holstered)
	var store := game.inventory.path
	game.free()
	assert(root.get_node("GameCursor")._hand_users==0)
	if DisplayServer.get_name()!="headless":
		var motion:=InputEventMouseMotion.new()
		motion.position=root.get_visible_rect().get_center()
		root.push_input(motion,true)
		assert(Input.get_current_cursor_shape()==Input.CURSOR_ARROW)
	for p in [store,file,file.get_basename()+".estate.json"]: DirAccess.remove_absolute(p)
	print("ESTATE_SKILLBAR_OK")
	quit()
