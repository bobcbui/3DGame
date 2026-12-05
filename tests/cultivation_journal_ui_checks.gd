extends SceneTree

const Session := preload("res://games/cultivation/cultivation_session.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Services := preload("res://games/cultivation/cultivation_services.gd")

func _initialize() -> void:
	create_timer(30.0, true, false, true).timeout.connect(func(): quit(1))
	call_deferred("_run")

func _run() -> void:
	var game := Session.new()
	game.profile_path = ""
	game.character_data = Profile.validate({"name": "铜浪城旅人"})
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(game)
	var ui := game.journal
	for size_px: Vector2i in [Vector2i(1440, 960), Vector2i(1000, 680)]:
		root.size = size_px
		for page: String in ui.JOURNAL_PAGES:
			ui.open_page(page)
			await process_frame
			await process_frame
			assert(ui.page_title.text == ui.JOURNAL_PAGES[page][0])
			assert(root.get_visible_rect().grow(1).encloses(ui.page_panel.get_global_rect()), page)
			assert(not game._game_mouse_locked and ui.dimmer.visible)
			ui.close_page()
	ui.open_page("quest")
	for entry: Array in [["ShopQuickButton", "shop"], ["RealmChallengesButton", "challenges"], ["SkillsQuickButton", "skills"],
			["BagQuickButton", "bag"], ["LiveMinimap", "map"], ["PartyButton", "party"], ["HelpButton", "help"],
			["CultivationSettingsButton", "settings"], ["QuestQuickButton", "quest"]]:
		await process_frame
		await process_frame
		var control := ui.find_child(entry[0], true, false) as Button
		_click(control.get_global_rect().get_center())
		assert(ui.active_page == entry[1], "%s did not open from the surrounding HUD" % entry[1])
	ui.close_page()
	game.progress.spirit_stones = 60
	var before := game.progress.count("pill")
	ui.open_shop("marsh")
	ui.shop_search.text = "小还丹"
	ui.shop_search.text_changed.emit(ui.shop_search.text)
	var quantity := ui.page_content.find_child("ShopQuantity", true, false) as SpinBox
	assert(quantity != null and quantity.max_value == 7)
	quantity.value = 3
	var buy := ui.page_content.find_child("Buy_pill", true, false) as Button
	assert("24" in buy.text)
	buy.pressed.emit()
	assert(game.progress.count("pill") == before + 3 and game.progress.spirit_stones == 36)
	Services.purchase(game.progress, "marsh", "pill", false, 99)
	assert(game.progress.count("pill") == before + 3 and game.progress.spirit_stones == 36)
	ui.shop_search.text = "没有这件货物"
	ui.shop_search.text_changed.emit(ui.shop_search.text)
	assert(ui.page_content.find_child("Buy_pill", true, false) == null)
	ui.open_page("map")
	await process_frame
	await process_frame
	var chart := ui._atlas_chart
	var forest: Vector2 = chart.sites.forest.point
	chart.set_map_zoom(1.75)
	assert(chart._unproject(chart._project(forest)).distance_to(forest) < 0.001)
	chart.hidden_layers.append("主城")
	chart.refresh_layers()
	assert(not chart.title_rects.has("home") and not chart.detail_candidates_at(chart._project(chart.sites.home.point)).has("home"))
	ui.open_page("settings")
	var slider := ui.settings_panel.find_child("LookSensitivity", true, false) as HSlider
	var apply := ui.settings_panel.find_child("SettingsApply", true, false) as Button
	slider.value = 145
	assert(not apply.disabled and game.settings.values.sensitivity == 100)
	apply.pressed.emit()
	assert(game.settings.values.sensitivity == 145 and apply.disabled)
	slider.value = 180
	ui.close_page()
	ui.open_page("settings")
	slider = ui.settings_panel.find_child("LookSensitivity", true, false)
	assert(slider.value == 145)
	ui.close_page()
	game.queue_free()
	await game.tree_exited
	print("MORPH_CULTIVATION_JOURNAL_UI_OK")
	quit()


func _click(point: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = point
	move.global_position = point
	root.push_input(move, true)
	for down: bool in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		click.position = point
		click.global_position = point
		click.pressed = down
		root.push_input(click, true)
