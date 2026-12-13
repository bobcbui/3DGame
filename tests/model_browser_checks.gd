extends SceneTree

const Hub := preload("res://game.tscn")
const Browser := preload("res://scripts/model_browser.gd")
const Profile := preload("res://scripts/character_profile.gd")
var shot_dir := ""

func _initialize() -> void:
	call_deferred("_check")

func _check() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shot_dir = arg.trim_prefix("--shots=")
	var path := "user://asset_test_%d.json" % OS.get_process_id()
	assert(Profile.write(Profile.defaults(), path) == OK)
	var hub := Hub.instantiate()
	hub.profile_path = path
	root.add_child(hub)
	await process_frame
	assert(not ResourceLoader.has_cached("res://games/cultivation/settlement_preview.gd"))
	assert(not ResourceLoader.has_cached("res://games/cultivation/cultivation_progress.gd"))
	await _capture("大厅")
	var tabs := hub.screen.find_child("LobbyTabs", true, false) as TabBar
	tabs.current_tab = 3
	var editor = hub._room_editor
	editor._select_category(editor.Pane.FACE)
	(editor.parameters.find_child("FaceChoice4", true, false) as Button).pressed.emit()
	editor._process(0.016)
	for source: Dictionary in editor.avatar.sources:
		for i in source.roles.size():
			var role: String = source.roles[i]
			var paint: ShaderMaterial = source.materials[i]
			if role.contains("EyeIris"):
				assert(is_equal_approx(paint.get_shader_parameter("iris_gloss"), 0.83))
			if role.contains("FaceBrow"):
				assert(is_equal_approx(paint.get_shader_parameter("ink_opacity"), lerpf(0.42,1.0,0.56)))
	editor.compare_button.button_down.emit()
	assert(editor.avatar.settings.iris_gloss == 50.0)
	editor.compare_button.button_up.emit()
	assert(editor.avatar.settings.iris_gloss == 83.0)
	editor.angle_buttons[1].pressed.emit()
	assert(is_equal_approx(editor.target_rotation, -PI / 2))
	editor.angle_buttons[0].pressed.emit()
	await _capture("捏脸")
	var open := hub.screen.find_child("LobbyAssetManagerButton", true, false) as Button
	open.pressed.emit()
	var browser: Browser = hub._model_browser
	await process_frame
	assert(browser.selected_id == Browser.Catalog.CURRENT)
	assert((browser.stage.model as MorphAvatar).settings == editor.data)
	await _capture("人物预览")
	var n := 0
	var parts := 0
	for id: String in browser.catalog.entries:
		browser._show(id)
		assert(is_instance_valid(browser.stage.model) and browser.stage._has_bounds, "No model geometry: " + id)
		if id.contains("#"):
			parts += 1
		n += 1
	assert(n >= 238 and parts >= 152 and browser.filter.item_count >= 9)
	assert(browser.catalog.entries.has("model://cultivation/wardrobe/fox_mask"))
	var house: Dictionary = browser.catalog.entries["res://games/cultivation/assets/houses/house_bamboo_1.glb"]
	assert(house.title.ends_with(" · 大开间") and house.group == "萝莉修仙传")
	assert(not ResourceLoader.has_cached("res://games/cultivation/settlement_preview.gd"))
	if not shot_dir.is_empty():
		for sample: Array in [
			["米白针织上衣", "res://assets/characters/equipment/victoria.res#cream_knit"],
			["青篁星杖", "res://games/cultivation/assets/models/relic_firefly_staff.glb"],
			["云绛交领袍", "res://games/cultivation/assets/models/wardrobe_shino.res#cloud_robe_skirt"]]:
			browser.search.text = sample[1]
			browser._filter_entries()
			await _capture(sample[0])
	var hat := "res://assets/characters/equipment/accessories.res#field_hat"
	browser.search.text = hat
	browser.search.text_changed.emit(hat)
	assert(browser.list.item_count == 1 and browser.selected_id == hat and browser.id_field.text == hat)
	await _capture("帽子")
	# Exercise the actual preview surface with full turns, then zoom and reset.
	var initial_yaw := browser.stage.yaw
	var center := browser.stage.get_global_rect().get_center()
	var start := center - Vector2(55, 0)
	var finish := center + Vector2(55, 0)
	for i in 8:
		_mouse(start, MOUSE_BUTTON_LEFT, true)
		var motion := InputEventMouseMotion.new()
		motion.position = finish
		motion.relative = finish - start
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(motion, true)
		_mouse(finish, MOUSE_BUTTON_LEFT, false)
	assert(absf(angle_difference(browser.stage.yaw, initial_yaw - 0.012 * 110 * 8)) < 0.001)
	_mouse(center, MOUSE_BUTTON_WHEEL_UP, true)
	assert(browser.stage.zoom > 1)
	browser.spin.button_pressed = true
	var previous := browser.stage.yaw
	browser.stage._process(0.4)
	assert(browser.stage.yaw != previous)
	browser.reset.pressed.emit()
	assert(browser.stage.yaw == initial_yaw and browser.stage.zoom == 1 and not browser.stage.spinning)
	if "--check-clipboard" in OS.get_cmdline_user_args():
		var previous_text := DisplayServer.clipboard_get()
		browser.copy.pressed.emit()
		var copied := DisplayServer.clipboard_get()
		DisplayServer.clipboard_set(previous_text)
		assert(copied == hat and browser.copy.text == "已复制")
	browser.search.text = "×无匹配条目×"
	browser.search.text_changed.emit(browser.search.text)
	assert(browser.list.item_count == 0 and browser.stage.model == null and browser.copy.disabled)
	browser.search.clear()
	browser.search.text_changed.emit("")
	for i in range(1, browser.filter.item_count):
		browser.filter.select(i)
		browser.filter.item_selected.emit(i)
		assert(browser.list.item_count > 0)
		for j in browser.list.item_count:
			assert(browser.catalog.entries[browser.list.get_item_metadata(j)].group == browser.filter.get_item_text(i))
	browser.filter.select(0)
	browser.search.text = "yunling_chain_bridge"
	browser._filter_entries()
	await _capture("锁链桥")
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	root.push_input(escape, true)
	assert(hub._model_browser == null and editor.is_visible_in_tree() and tabs.current_tab == 3)
	assert(editor.data.iris_gloss == 83.0 and Profile.read(path).iris_gloss == 50.0)
	open.pressed.emit()
	hub._model_browser.close_requested.emit()
	hub.free()
	DirAccess.remove_absolute(path)
	print("MODEL_BROWSER_OK total=", n, " library_parts=", parts, " full turns, search, groups, original appearance and return")
	quit()

func _mouse(at: Vector2, index: MouseButton, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.button_index = index
	event.pressed = down
	root.push_input(event, true)

func _capture(title: String) -> void:
	if shot_dir.is_empty():
		return
	for i in 14:
		await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(shot_dir.path_join(title + ".png")) == OK)

