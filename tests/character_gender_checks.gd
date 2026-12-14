extends SceneTree

const Profile := preload("res://scripts/character_profile.gd")
const Hub := preload("res://game.tscn")
const RoomEditor := preload("res://scripts/lobby_character_editor.gd")
const Game := preload("res://games/princess/princess_session.gd")

func _initialize() -> void:
	create_timer(34.0,true,false,true).timeout.connect(func():
		push_error("Character gender checks timed out")
		quit(1))
	check.call_deferred()

func check() -> void:
	var path := "user://gender-check-%d.json" % OS.get_process_id()
	assert(Profile.write_record({"format":Profile.FORMAT,"version":1,"character":{"name":"澄月","jaw":45.0}},path) == OK)
	assert(Profile.read(path).gender == "female")
	var hub := Hub.instantiate()
	hub.profile_path = path
	root.add_child(hub)
	var tabs := hub.screen.find_child("LobbyTabs",true,false) as TabBar
	tabs.current_tab = hub.LobbyTab.FACE
	await process_frame
	var studio := hub.screen.find_child("RoomEditor",true,false) as RoomEditor
	assert(is_instance_valid(studio))
	var original_path: String = studio.avatar.model.scene_file_path
	studio.gender_buttons.male.pressed.emit()
	assert(studio.data.gender == "male" and studio.avatar.masculine)
	assert(studio.avatar.model.scene_file_path != original_path)
	assert(studio.avatar.model.scene_file_path.ends_with("Rosewatch_Adventurer.glb"))
	assert(studio.avatar.skeleton.find_bone("J_Bip_R_Hand") >= 0)
	assert(studio.avatar.expression_face.mesh.get_blend_shape_count() == 4)
	assert(not studio.avatar.wardrobe_nodes.has("top") and not studio.avatar.wardrobe_nodes.has("pants"))
	assert(studio.embedded_presets.visible and studio.preset_buttons.size() == Profile.MALE_PRESETS.size())
	assert(active_male_hair(studio.avatar) == 0)
	var first_palette: String = studio.data.hair_color
	var first_face: float = studio.data.face_length
	studio.preset_buttons[1].pressed.emit()
	assert(active_male_hair(studio.avatar) == 1 and studio.data.hair_color != first_palette and studio.data.face_length != first_face)
	assert(studio.data.hair_color != Profile.PRESETS[1][2] and studio.data.name == "远舟")
	studio._undo()
	assert(active_male_hair(studio.avatar) == 0 and studio.data.hair_color == first_palette)
	studio.name_field.text = "远舟试演"
	studio.data.name = studio.name_field.text
	studio.data.jaw = 63.0
	studio._set_bangs(2)
	assert(active_male_hair(studio.avatar) == 2)
	studio._select_category(studio.Pane.BODY)
	assert(has_caption(studio.parameters,"体型") and studio.parameters.find_children("*","HSlider",true,false).is_empty())
	studio.gender_buttons.female.pressed.emit()
	assert(studio.data.name == "澄月" and studio.data.jaw == 45.0)
	assert(not studio.avatar.masculine and studio.avatar.model.scene_file_path == original_path)
	assert(not studio.embedded_presets.visible)
	assert(has_caption(studio.parameters,"身高") and studio.parameters.find_child("BuildChoice4",true,false))
	studio.gender_buttons.male.pressed.emit()
	assert(studio.data.name == "远舟试演" and studio.data.jaw == 63.0 and studio.data.bangs == 2)
	studio._select_category(studio.Pane.HAIR)
	studio._set_bangs(18)
	assert(studio.data.hair_style == 18 and studio.hair_page == 1)
	studio.save_button.pressed.emit()
	var recorded := Profile.appearances(path)
	assert(recorded.male.name == "远舟试演" and recorded.female.name == "澄月")
	assert(Profile.read(path).gender == "male")
	tabs.current_tab = hub.LobbyTab.GAMES
	await process_frame
	(hub.screen.find_child("PlayCultivation",true,false) as Button).pressed.emit()
	await hub.game_entered
	var play := hub.screen as Game
	assert(is_instance_valid(play) and play.character.masculine and play.character.settings.name == "远舟试演")
	assert(active_male_hair(play.character) == 1 and play.character.settings.hair_style == 18)
	assert(is_instance_valid(play.character.hair_accessory.strands))
	assert(play.character.hair_accessory.strands.layers == play.character.render_layer)
	var guest:=Game.Inventory.make_id()
	play.room.avatars[guest]=Profile.validate(recorded.female.merged(Profile.hair_choice("female",9),true))
	play.room.members[guest]={"name":"澄月","build":false}
	play.room.positions[guest]=[play.player.global_position+Vector3.RIGHT*2.0,0.0,0,"rose"]
	play._update_visitors(.016)
	assert(not play._visitors[guest].masculine and play._visitors[guest].model.scene_file_path==original_path)
	assert(play._visitors[guest].settings.name=="澄月" and play.character.settings.gender=="male")
	assert(play._visitors[guest].settings.hair_style == 9 and is_instance_valid(play._visitors[guest].hair_accessory.strands))
	for appearance: Dictionary in [play.room.avatars[guest], recorded.male]:
		if appearance.gender == "male":
			play.sandbox.toggle()
			play.sandbox.select(1)
			assert(play.sandbox.hand.item == "pickaxe")
		await _switch_body(play, appearance)
		play._update_foot_contacts()
		for index in play.foot_bones.size():
			var side := "L" if index == 0 else "R"
			assert(play.foot_bones[index] == play.character.skeleton.find_bone("J_Bip_%s_Foot" % side))
	play.sandbox.toggle()
	play._set_holstered(false)
	await _switch_body(play,recorded.female.merged({"outfit_base":1}, true))
	await _switch_body(play,recorded.female.merged({"outfit_base":0}, true))
	await _switch_body(play,recorded.male)
	var same_grip := play.weapon_hand
	var same_arm := play._travel_arms[0]
	play.character.build(recorded.male.merged(Profile.hair_choice("male", 4),true))
	assert(play.weapon_hand == same_grip and play._travel_arms[0] == same_arm)
	play._set_holstered(true)
	var visitor := play._visitors[guest]
	play.room.positions[guest].append(true)
	play._update_visitors(.016)
	assert(visitor.motion.low_stance)
	play.room.avatars.erase(guest)
	play.room.members.erase(guest)
	play._room_changed()
	play._update_visitors(.016)
	assert(visitor.is_queued_for_deletion() and not play._visitors.has(guest))
	play._exit()
	hub.queue_free()
	await process_frame
	DirAccess.remove_absolute(path)
	print("CHARACTER_GENDER_OK legacy migration, both editors, fitted clothing, independent saves and in-game rig")
	quit()

func _switch_body(game: Game, appearance: Dictionary) -> void:
	var previous: WeakRef = weakref(game.character.skeleton)
	var stowed := game.holstered
	var finish: String = game.weapon_hand.get_meta("finish")
	var tool := game.sandbox.hand.item
	game.character.build(appearance)
	var skeleton := game.character.skeleton
	assert(game.weapon_hand.get_parent() == skeleton and game.weapon_view.get_parent() == game.weapon_hand)
	assert(game.holstered == stowed and game.weapon_hand.get_meta("finish") == finish)
	assert(game.weapon_hand.bone_name == (Game.WeaponGrip.BACK if stowed else Game.WeaponGrip.HAND))
	if not tool.is_empty():
		assert(game.sandbox.hand.item == tool and game.sandbox.hand.grip.get_parent() == skeleton)
		assert(game.character.motion._right_weapon == game.sandbox.hand.grip)
	elif not stowed:
		assert(game.character.motion._right_weapon == game.weapon_hand)
	assert(not game._legs.is_empty() and not game._travel_arms.is_empty())
	for part: MeshInstance3D in game._legs + game._travel_arms:
		assert(part.get_node(part.skeleton) == skeleton)
	await process_frame
	await process_frame
	assert(previous.get_ref() == null and is_instance_valid(game.weapon_hand))
	game._refresh()

func active_male_hair(avatar: MorphAvatar) -> int:
	var variants := 0
	var selected := -1
	for source: Dictionary in avatar.sources:
		if not source.has("hair_variant"):
			continue
		variants += 1
		if (source.node as MeshInstance3D).visible:
			assert(selected == -1)
			selected = int(source.hair_variant)
	assert(variants == 3 and selected >= 0)
	return selected

func has_caption(panel: Control, value: String) -> bool:
	for child: Label in panel.find_children("*","Label",true,false):
		if value in child.text: return true
	return false
