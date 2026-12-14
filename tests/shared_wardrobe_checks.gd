extends SceneTree

const Hub := preload("res://game.tscn")
const Profile := preload("res://scripts/character_profile.gd")
const Wardrobe := preload("res://scripts/character_wardrobe.gd")
const Avatar := preload("res://scripts/rigged_avatar.gd")
const Cultivation := preload("res://games/cultivation/cultivation_session.gd")
const Shooter := preload("res://games/shooter/shooter_session.gd")

var save_path := "user://shared_wardrobe_check_%d.json" % OS.get_process_id()

func _initialize() -> void:
	create_timer(40).timeout.connect(func():
		_clean()
		push_error("Shared wardrobe checks did not complete")
		quit(1))
	call_deferred("_check")

func _check() -> void:
	var legacy := {"name": "试衣旅人", "bangs": 0}
	assert(Profile.write_record({"format": Profile.FORMAT, "version": 1, "character": legacy}, save_path) == OK)
	assert(Profile.read(save_path).wardrobe.is_empty())
	assert(Profile.validate({"wardrobe": {"hat": "field_hat", "top": "denim", "shoes": 1, "invalid": "field_hat"}}).wardrobe == {"hat": "field_hat"})
	# This fixture exercises every mesh and both rigs on a fully unlocked character.
	for id: String in Profile.Collection.SOURCES:
		assert(Profile.Collection.grant(save_path, id) == OK)
	var hub := Hub.instantiate()
	hub.profile_path = save_path
	root.add_child(hub)
	await process_frame
	assert(hub.screen.name == "Lobby")
	var outfit := _check_workshop(hub)
	var games := ["PlayCultivation", "PlayCargoShip", "PlayRunner", "PlayHarbor", "PlayRacing", "PlayDefense", "PlayCourier"]
	for button_name: String in games:
		_press(hub.screen, button_name)
		await hub.game_entered
		_verify_outfit(hub.screen.character, outfit)
		assert(hub.screen.character.settings.hair_style == 9)
		var strands: MeshInstance3D = hub.screen.character.hair_accessory.strands
		assert(is_instance_valid(strands) and strands.layers == hub.screen.character.render_layer)
		if hub.screen is Cultivation:
			hub.screen.journal.wardrobe_apply_requested.emit({"head": "cloud_cap"})
			assert(not hub.screen.character.wardrobe_nodes.hat.visible)
			hub.screen.journal.wardrobe_apply_requested.emit({})
			assert(hub.screen.character.wardrobe_nodes.hat.visible)
		elif hub.screen is Shooter:
			var visible_ids := []
			for piece: MeshInstance3D in hub.screen.lower_body:
				visible_ids.append(piece.get_meta("item_id"))
			for slot: String in ["top", "pants", "shoes"]:
				assert(outfit[slot] in visible_ids)
			for slot: String in ["hat", "glasses", "backpack"]:
				assert(outfit[slot] not in visible_ids)
			var sleeve_ids := []
			var arm_rig: Skeleton3D = hub.screen.viewmodel.arms.get_meta("arm_rig")
			for piece in arm_rig.get_children():
				if piece.has_meta("item_id"):
					sleeve_ids.append(piece.get_meta("item_id"))
			assert(sleeve_ids == [outfit.top], "The held-weapon camera should only keep skinned wardrobe sleeves")
		hub.screen.exit_requested.emit()
		assert(hub.screen.name == "Lobby")
		await process_frame
	hub.queue_free()
	for frame in 8:
		await process_frame
	_clean()
	print("MORPH_SHARED_WARDROBE_OK: legacy save, two rigs, all shared items, history, persistent outfit and all seven games")
	quit()

func _check_workshop(hub: Control) -> Dictionary:
	var tabs := hub.screen.find_child("LobbyTabs", true, false) as TabBar
	tabs.current_tab = hub.LobbyTab.WARDROBE
	var studio = hub.screen.find_child("RoomEditor", true, false)
	assert(studio.wardrobe_tools.visible and not studio.face_tools.visible)
	tabs.current_tab = hub.LobbyTab.FACE
	assert(studio.face_tools.visible)
	tabs.current_tab = hub.LobbyTab.WARDROBE
	var outfit := {}
	var avatar: Avatar = studio.avatar
	for rig_style: int in [0, 1]:
		_press(studio, "OutfitBase%d" % rig_style)
		var body_rig := avatar.skeleton
		studio._set_bangs(1 - rig_style)
		assert(avatar.skeleton == body_rig)
		assert(avatar.current_style == rig_style)
		for slot_index in Wardrobe.SLOTS.size():
			var slot: String = Wardrobe.SLOTS[slot_index]
			_press(studio, "WardrobeSlot%d" % slot_index)
			if slot_index == 0:
				assert(studio.view_mode == 2 and is_equal_approx(studio.target_rotation, PI))
			elif slot_index == 1:
				assert(studio.view_mode == 1)
			if slot == "top":
				var jacket := Wardrobe.item(slot,"mint_jacket",rig_style)
				assert(studio.wardrobe_titles[1].text == jacket[1])
				assert(studio.wardrobe_thumbnails[1].texture.resource_path == Wardrobe.thumbnail_path(jacket[0],rig_style))
			for choice in range(1, Wardrobe.ITEMS[slot].size()+1):
				_press(studio, "WardrobeItem%d" % choice)
				outfit[slot] = Wardrobe.ITEMS[slot][choice - 1][0]
				_verify_outfit(avatar, outfit)
			if rig_style == 0 and slot == "top":
				# The skirt now has an independent surface on both rigs.
				var body: Dictionary = avatar.sources[0]
				var skirt: int = body.roles.find("Voyager_Bottoms_CLOTH")
				assert(skirt >= 0 and not body.materials[skirt].get_shader_parameter("wardrobe_hidden"))
		assert(not avatar.wardrobe_nodes.has("original"))
		for look: String in Wardrobe.LOOKS:
			studio.look_buttons[look].pressed.emit()
			_verify_outfit(avatar, outfit.merged(Wardrobe.LOOKS[look], true))
			studio._undo()
			_verify_outfit(avatar, outfit)
	_press(studio, "WardrobeItem0")
	assert(not avatar.wardrobe_nodes.has("shoes"))
	studio.undo_button.pressed.emit()
	_verify_outfit(avatar, outfit)
	studio.redo_button.pressed.emit()
	assert(not avatar.wardrobe_nodes.has("shoes"))
	studio.undo_button.pressed.emit()
	studio._reset_wardrobe()
	assert(avatar.wardrobe_nodes.is_empty())
	studio.undo_button.pressed.emit()
	_verify_outfit(avatar, outfit)
	tabs.current_tab = hub.LobbyTab.FACE
	studio._select_category(studio.Pane.HAIR)
	studio._set_bangs(9)
	_verify_outfit(avatar, outfit)
	studio.save_button.pressed.emit()
	tabs.current_tab = hub.LobbyTab.GAMES
	assert(hub.screen.name == "Lobby" and Profile.read(save_path).wardrobe == outfit)
	_verify_outfit(hub.lobby_avatar, outfit)
	return outfit

func _verify_outfit(avatar: Avatar, outfit: Dictionary) -> void:
	assert(avatar.settings.wardrobe == outfit)
	for slot: String in outfit:
		var piece: Node3D = avatar.wardrobe_nodes.get(slot)
		assert(is_instance_valid(piece) and piece.visible and piece.get_meta("item_id") == outfit[slot])
		if slot in ["hat", "glasses", "backpack"]:
			assert(piece is BoneAttachment3D and piece.get_child(0).layers == avatar.render_layer)
		else:
			assert(piece is MeshInstance3D and piece.skin != null and piece.layers == avatar.render_layer)
	if outfit.has("top"):
		for source: Dictionary in avatar.sources:
			for i in source.roles.size():
				if String(source.roles[i]).contains("_Tops_"):
					var material: ShaderMaterial = source.materials[i]
					assert(material.get_shader_parameter("wardrobe_hidden"))
					if material.next_pass:
						assert(material.next_pass.get_shader_parameter("wardrobe_hidden"))

func _press(screen: Control, button_name: String) -> void:
	var button := screen.find_child(button_name, true, false) as Button
	assert(is_instance_valid(button) and button.is_visible_in_tree() and not button.disabled)
	button.pressed.emit()

func _clean() -> void:
	preload("res://tests/cosmetic_fixture.gd").clear(save_path)
	for extension in [".json", ".cultivation.json", ".cultivation.settings.cfg", ".runner.cfg", ".racing.cfg", ".courier.cfg"]:
		DirAccess.remove_absolute(save_path.get_basename() + extension)
