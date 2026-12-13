extends SceneTree

const Hub := preload("res://game.tscn")
const Profile := preload("res://scripts/character_profile.gd")
const Progress := preload("res://games/cultivation/cultivation_progress.gd")
const Inventory := preload("res://scripts/lobby_inventory.gd")
const Editor := preload("res://scripts/lobby_character_editor.gd")

var path := "user://lobby_tabs_check_%d.json" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("_check")

func _check() -> void:
	var character := Profile.defaults()
	character.name = "试衣旅人"
	assert(Profile.write(character, path) == OK)
	var progress := Progress.new(Progress.path_for_profile(path))
	progress.items["spirit_ore"] = 7
	progress.items["blade"] = 1
	progress.items["fox_mask"] = 1
	assert(progress.save() == OK)
	var hub := Hub.instantiate()
	hub.profile_path = path
	root.add_child(hub)
	await process_frame
	await process_frame
	var tabs := hub.screen.find_child("LobbyTabs", true, false) as TabBar
	assert(tabs.current_tab == 0 and tabs.tab_count == 4)
	assert(hub.screen.find_child("EditCharacter", true, false) == null)
	assert(hub.screen.find_child("OpenWardrobe", true, false) == null)
	for i in 4:
		assert(tabs.get_tab_title(i) == ["游戏", "背包", "装扮", "捏脸"][i])
		if i > 0:
			var rect := tabs.get_tab_rect(i)
			_click(tabs.global_position + Vector2(rect.position.x + 2.0, rect.get_center().y))
			assert(tabs.current_tab == 0, "Clicking between lobby tabs changed the page")
	var catalog := hub.screen.find_child("GameCatalog", true, false) as Control
	var star := catalog.find_child("StarPlayTown", true, false) as Button
	for entry in hub.GAMES:
		var card := catalog.find_child(entry.button_name, true, false) as Button
		assert(card and card.accessibility_name == entry.title)
		assert(card.accessibility_description == entry.description)
	assert(star.accessibility_name == "收藏 · 小镇天际线")
	_click(star.get_global_rect().get_center())
	assert(star.accessibility_name == "取消收藏 · 小镇天际线")
	assert(not hub._loading_screen and Profile.read_record(hub.Library.library_path(path)).favorites == ["PlayTown"])
	catalog.find_child("FavoriteGames", true, false).pressed.emit()
	assert(catalog.find_child("PlayTown", true, false) and not catalog.find_child("PlayRunner", true, false))
	catalog.find_child("StarPlayTown", true, false).pressed.emit()
	assert(catalog.find_child("EmptyLibrary", true, false))
	catalog.find_child("AllGames", true, false).pressed.emit()
	var query := catalog.find_child("GameSearch", true, false) as LineEdit
	for word in ["竞速", "速度", ""]:
		query.text = word
		query.text_changed.emit(word)
		assert(catalog.find_child("PlayRacing", true, false))
		assert(word.is_empty() == (catalog.find_child("PlayTown", true, false) != null))
	await process_frame
	await process_frame
	var page := hub.screen.find_child("GamePage", true, false) as Label
	hub.screen.find_child("MoreGames", true, false).pressed.emit()
	await process_frame
	assert(page.text == "2 / 3")
	_click_tab(tabs, 1)
	var bag := hub.screen.find_child("Inventory", true, false) as Inventory
	var pieces := bag.find_children("BagItem_*", "Button", true, false)
	assert(pieces.size() == 6)
	for id: String in Profile.Collection.STARTER:
		assert(bag.find_child("BagItem_" + id, true, false) != null)
	for id in ["spirit_ore", "blade", "jade_pin", "night_jacket"]:
		assert(bag.find_child("BagItem_" + id, true, false) == null)
	bag.find_child("BagItem_fox_mask", true, false).pressed.emit()
	bag.action.pressed.emit()
	assert(Progress.new(Progress.path_for_profile(path)).wardrobe_outfit().face == "fox_mask")
	bag.find_child("BagItem_field_hat", true, false).pressed.emit()
	bag.action.pressed.emit()
	assert(tabs.current_tab == 2)
	var editor := hub.screen.find_child("RoomEditor", true, false) as Editor
	assert(editor.avatar == hub.lobby_avatar and editor.wardrobe_tools.is_visible_in_tree())
	editor.wardrobe_slots[1].pressed.emit()
	editor.wardrobe_items[1].pressed.emit()
	var hat: String = editor.data.wardrobe.hat
	var gear := editor.data.duplicate(true)
	var checkpoint := editor.undo_stack.size()
	var preview: Button = editor.look_buttons["薄荷轻旅"]
	preview.button_down.emit()
	assert(editor.avatar.settings.wardrobe.top == "mint_jacket" and editor.view_mode == 2)
	assert(editor.data == gear and not editor.owned_cosmetics.has("mint_jacket"))
	preview.button_up.emit()
	preview.pressed.emit()
	assert(editor.avatar.settings == gear and editor.undo_stack.size() == checkpoint and editor.view_mode == 1)
	preview.button_down.emit()
	root.focus_exited.emit()
	assert(editor.avatar.settings == gear)
	var daily: Button = editor.look_buttons["暖杏日常"]
	daily.pressed.emit()
	assert(editor.data.wardrobe == gear.wardrobe.merged(Profile.Wardrobe.LOOKS["暖杏日常"], true))
	assert(editor.undo_stack.size() == checkpoint + 1 and editor.data.wardrobe.hat == hat)
	editor._undo()
	assert(editor.data == gear)
	editor._redo()
	assert(editor.data.wardrobe.pants == "denim")
	editor._select_wardrobe_slot(1)
	preview.button_down.emit()
	_click_tab(tabs, 3)
	assert(editor.face_tools.is_visible_in_tree() and not editor.wardrobe_tools.visible)
	assert(editor.avatar.settings == editor.data and editor.data.wardrobe.top == "cream_knit")
	var poses := editor.pose_menu.get_popup()
	var before := editor.data.duplicate(true)
	poses.id_pressed.emit(1)
	assert(editor.avatar.motion.gesture == editor.avatar.motion.Gesture.RAISE_HAND)
	poses.id_pressed.emit(2)
	var facing := editor.avatar.rotation.y
	for i in 15:
		editor._process(.07)
	assert(absf(angle_difference(facing,editor.avatar.rotation.y)) > .45)
	poses.id_pressed.emit(3)
	editor._process(.15)
	assert(editor.incline.visible and editor.avatar.motion.ground_normal.z != 0.0)
	poses.id_pressed.emit(editor.SHADE_ID)
	assert(not editor.original_lights.is_empty() and editor.data == before)
	editor._select_category(editor.Pane.FACE)
	(editor.parameters.find_child("FaceChoice1", true, false) as Button).pressed.emit()
	editor._select_category(editor.Pane.HAIR)
	editor.hair_pages.get_child(1).pressed.emit()
	(editor.parameters.find_child("HairChoice17",true,false) as Button).pressed.emit()
	editor.name_field.text = ""
	editor.name_field.text_changed.emit("")
	_click_tab(tabs, 0)
	assert(tabs.current_tab == 3 and editor.visible and Profile.read(path).name == character.name)
	editor.name_field.text = "小莓"
	editor.name_field.text_changed.emit("小莓")
	_click_tab(tabs, 0)
	assert(catalog.visible and not editor.visible and page.text == "2 / 3")
	assert(editor.original_lights.is_empty() and not editor.incline.visible and editor.fit_action==0)
	var saved := Profile.read(path)
	assert(saved.name == "小莓" and saved.wardrobe.hat == hat)
	assert(saved.face_width == Profile.face_choice("female",1).face_width and saved.hair_style == 17)
	assert(hub.lobby_avatar.settings == saved and hub.profile == saved)
	_click_tab(tabs, 2)
	assert(editor.wardrobe_tools.visible and editor.data == saved)
	assert(editor.wardrobe_items[2].disabled)
	editor._equip_wardrobe_index(2)
	assert(editor.data.wardrobe.hat == hat)
	editor.wardrobe_items[0].pressed.emit()
	editor.save_button.pressed.emit()
	assert(Profile.read(path) == hub.profile and hub.profile == editor.data)
	_click_tab(tabs, 0)
	_assert_fills_window(hub.screen)
	if "--all-games" in OS.get_cmdline_user_args():
		for entry in hub.GAMES:
			hub.screen.find_child(str(entry.button_name), true, false).pressed.emit()
			await hub.game_entered
			await process_frame
			_assert_fills_window(hub.screen)
			var surface := hub.screen.viewport.get_parent() as SubViewportContainer
			assert(surface.get_global_rect().is_equal_approx(hub.screen.get_global_rect()))
			assert(Vector2(hub.screen.viewport.size).distance_to(surface.size) <= 2)
			if "--fullscreen" in OS.get_cmdline_args():
				assert(root.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN])
			print("FILLED ", entry.title, " ", hub.screen.viewport.size, " -> ", root.size)
			hub.screen.exit_requested.emit()
			await process_frame
	hub.free()
	for suffix in [".json", ".library.json", ".cultivation.json", ".cultivation.settings.cfg", ".runner.cfg", ".racing.cfg", ".courier.cfg"]:
		DirAccess.remove_absolute(path.get_basename() + suffix)
	print("MORPH_LOBBY_TABS_OK ", root.size, " canvas ", root.get_visible_rect().size)
	quit()

func _click_tab(tabs: TabBar, index: int) -> void:
	_click(tabs.global_position + tabs.get_tab_rect(index).get_center())

func _click(point: Vector2) -> void:
	for down: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.position = point
		root.push_input(click, true)

func _assert_fills_window(control: Control) -> void:
	var visible := root.get_visible_rect()
	assert(root.content_scale_aspect == Window.CONTENT_SCALE_ASPECT_EXPAND)
	assert(visible.is_equal_approx(control.get_global_rect()))
	var window_aspect := float(root.size.x) / root.size.y
	assert(absf(visible.size.aspect() - window_aspect) < 0.003)

