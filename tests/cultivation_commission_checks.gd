extends SceneTree

const Avatar := preload("res://scripts/rigged_avatar.gd")
const Data := preload("res://games/cultivation/cultivation_data.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Progress := preload("res://games/cultivation/cultivation_progress.gd")
const Session := preload("res://games/cultivation/cultivation_session.gd")
const Catalog := Data.Commissions
const PURCHASE_WEAPON := "bamboo_flight"
const NAMED_MANUALS := {
	"first_bandit": ["manual_frost", "dew_mending"],
	"summit_challenge": ["manual_thunder", "wave"],
	"temple": ["manual_grove", "bell_gust"],
}

var profile_path := "user://cultivation_commission_check_%d_%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
var save_path := profile_path.get_basename() + ".cultivation.json"
var game: Session

func _initialize() -> void:
	create_timer(60).timeout.connect(func():
		DirAccess.remove_absolute(save_path)
		push_error("Cultivation commission checks did not complete")
		quit(1)
	)
	call_deferred("_check")

func _check() -> void:
	assert(_check_legacy())
	_open_session()
	assert(_check_unrecovered_medicine_rack())
	assert(_inspect_open_catalog())
	assert(_check_open_arts_and_empty_manuals())
	assert(_clear_original_frost())
	assert(_check_unrecovered_medicine_rack())
	assert(await _accept_catalog())
	assert(_claim("first_bandit"))
	assert(await _read_manual("first_bandit"))
	assert(await _check_wolf_trail())
	assert(_check_medicine_rack("ready"))
	assert(_claim("wolf_trail"))
	assert(_check_medicine_rack("claimed"))
	assert(await _check_reloaded_medicine_rack())
	assert(_complete_courier())
	assert(_claim("courier"))
	assert(await _complete_outfit())
	assert(_claim("outfit"))
	assert(_complete_ink_trail())
	assert(_claim("ink_trail"))
	for id: String in ["summit_challenge", "temple", "night_tide"]:
		var target := game.progress.commission_book.current(id, game.progress.commission_facts())
		if target.event == "learn":
			_travel_current(id)
			var site := Data.teacher_for(target.id)
			game._show_lessons(site)
			_action(Data.SKILLS[target.id].name)
			_action("学习" + str(Data.SKILLS[target.id].name))
			assert(game.progress.learned(target.id))
			_close_page()
			target = game.progress.commission_book.current(id, game.progress.commission_facts())
		assert(target.event == "clear", "Unexpected target before realm for " + id)
		_travel_current(id)
		_clear_and_claim_realm(target.id)
		assert(_claim(id))
		if NAMED_MANUALS.has(id):
			assert(await _read_manual(id))
		await process_frame
	_track_first_chapter()
	var save := Profile.read_record(save_path)
	assert(int(save.version) >= 13)
	var loaded := Progress.new(save_path)
	assert(loaded.commission_book.tracked.is_empty() and loaded.chapter_book.tracked == "echo_01")
	assert(loaded.chapter_book.step_index("echo_01") == 1)
	assert(loaded.stage == Data.Quest.ARRIVAL and loaded.station_book.deliveries == 1 and loaded.station_book.bounties == 1)
	assert(loaded.realm_clears.frost == 2)
	for id: String in Catalog.JOBS:
		assert(loaded.commission_book.status(id, loaded.commission_facts()) == "claimed")
	for reward: Array in NAMED_MANUALS.values():
		assert(loaded.count(reward[0]) == 1)
	game.queue_free()
	await game.tree_exited
	assert(await _check_legacy_manuals())
	assert(await _check_purchase_before_acceptance())
	assert(_check_purchase_record_validation())
	assert(DirAccess.remove_absolute(save_path) == OK)
	print("MORPH_CULTIVATION_COMMISSIONS_OK")
	quit()

func _check_legacy() -> bool:
	assert(Profile.write_record({"format": Progress.FORMAT, "version": 12, "travel_marker": "way_watch",
		"items": {"bamboo_flight": 1, "rubbing": 1}, "field_rubbings": ["archive"], "defeated": 3,
		"realm_clears": {"frost": 1, "thunder": 1, "grove": 1, "tide": 1},
		"chapter_book": {"tracked": "echo_01", "records": {"echo_01": {"step": 1, "count": 1}}},
		"station_book": {"visited": ["forest"], "deliveries": 1, "bounties": 1}}, save_path) == OK)
	var old := Progress.new(save_path)
	assert(old.travel_marker == "way_watch" and old.chapter_book.step_count("echo_01") == 1)
	assert(old.station_book.deliveries == 1 and old.station_book.bounties == 1)
	assert(old.commission_book.tracked.is_empty())
	assert(old.commission_facts().buy.get(PURCHASE_WEAPON, 0) == 1)
	for id: String in Catalog.JOBS:
		assert(old.commission_book.status(id, old.commission_facts()) == "available")
		assert(old.commission_book.accept(id))
		assert(old.commission_book.status(id, old.commission_facts()) == ("active" if id == "wolf_trail" else "ready"))
	assert(old.commission_book.wolf_target().id == "hunter")
	return DirAccess.remove_absolute(save_path) == OK

func _inspect_open_catalog() -> bool:
	assert(Catalog.JOBS.size() == 8 and game.progress.stage == Data.Quest.ARRIVAL)
	_commission_page()
	for id: String in Catalog.JOBS:
		_select(id)
		assert(not _button("CommissionAcceptButton").disabled)
		assert(_button("CommissionClaimButton").disabled)
		if NAMED_MANUALS.has(id):
			assert(_check_manual_preview(id))
	_press(KEY_F1)
	assert(game.journal.active_page == "help")
	var search := game.journal.find_child("HelpSearch", true, false) as LineEdit
	assert(search != null)
	search.text = "寒辙寻车"
	search.text_changed.emit(search.text)
	assert(_has_text(game.journal.page_content, "寒辙寻车"))
	search.text = "晒药架"
	search.text_changed.emit(search.text)
	assert(_has_text(game.journal.page_content, "寒辙寻车 · 晒药架"))
	search.text = "委托秘笈"
	search.text_changed.emit(search.text)
	assert(_has_text(game.journal.page_content, "委托秘笈与术法跳转"))
	_press(KEY_M)
	assert(game.journal.active_page == "help")
	_close_page()
	return true

func _check_open_arts_and_empty_manuals() -> bool:
	_press(KEY_B)
	_button("BagFilter_manual").pressed.emit()
	assert(game.journal.active_page == "bag")
	for reward: Array in NAMED_MANUALS.values():
		var manual: String = reward[0]
		assert(game.progress.count(manual) == 0)
		assert(game.journal.page_content.find_child("BagItem_" + manual, true, false) == null)
		game.journal.item_requested.emit(manual)
		assert(game.journal.active_page == "bag")
	_close_page()
	_press(KEY_K)
	var search := game.journal.find_child("SkillSearch", true, false) as LineEdit
	for reward: Array in NAMED_MANUALS.values():
		var art: String = reward[1]
		assert(Data.SKILLS.has(art) and game.progress.skill_level(art) == 1)
		search.text = Data.SKILLS[art].name
		search.text_changed.emit(search.text)
		assert(game.journal.page_content.find_child("Skill_" + art, true, false) != null)
		var assign := game.journal.page_content.find_child("Slot_%s_0" % art, true, false) as Button
		assert(not game.progress.learned(art) and (assign == null or assign.disabled))
	_close_page()
	return true

func _check_legacy_manuals() -> bool:
	var legacy := {"format": Progress.FORMAT, "version": 19, "xp": 41, "spirit_stones": 37,
		"items": {"manual": 1, "manual_grove": "invalid", "manual_thunder": 99, "manual_invented": 1},
		"commission_book": {"accepted": ["summit_challenge"], "claimed": ["first_bandit", "first_bandit", "temple", "fake"]}}
	assert(Profile.write_record(legacy, save_path) == OK)
	_open_session()
	assert(game.progress.count("manual_frost") == 1 and game.progress.count("manual_grove") == 1)
	assert(game.progress.count("manual_thunder") == 0 and game.progress.count("manual_invented") == 0)
	assert(game.progress.xp == 41 and game.progress.spirit_stones == 37)
	assert(await _read_manual("temple"))
	_press(KEY_B)
	_button("BagFilter_manual").pressed.emit()
	assert(game.journal.page_content.find_child("BagItem_manual_thunder", true, false) == null)
	assert(game.journal.page_content.find_child("ReadManual_manual_invented", true, false) == null)
	game.journal.item_requested.emit("manual_invented")
	game.journal.item_requested.emit("manual_thunder")
	game.journal.open_skill_art("manual_invented")
	assert(game.journal.active_page == "bag" and game.progress.xp == 41)
	_button("BagItem_manual").pressed.emit()
	var ordinary := _button("Use_manual")
	assert(ordinary.text == "参悟")
	ordinary.pressed.emit()
	assert(game.progress.count("manual") == 0 and game.progress.xp == 49 and game.progress.spirit_stones == 37)
	var restored := Progress.new(save_path)
	assert(restored.count("manual_frost") == 1 and restored.count("manual_grove") == 1)
	assert(restored.count("manual_thunder") == 0 and restored.count("manual") == 0 and restored.xp == 49)
	game.queue_free()
	await game.tree_exited
	return true

func _check_manual_preview(id: String) -> bool:
	var reward: Array = NAMED_MANUALS[id]
	var preview := game.journal.page_content.find_child("CommissionManualReward", true, false) as Label
	assert(preview != null and preview.is_visible_in_tree())
	assert(str(Data.ITEMS[reward[0]][0]) in preview.text)
	return true

func _read_manual(id: String) -> bool:
	var reward: Array = NAMED_MANUALS[id]
	var manual: String = reward[0]
	var art: String = reward[1]
	assert(game.progress.count(manual) == 1)
	var already_known := game.progress.learned(art)
	var file_before := FileAccess.get_file_as_string(save_path)
	var items_before := game.progress.items.duplicate(true)
	var shortcuts_before := game.progress.slots.duplicate()
	var xp_before := game.progress.xp
	var stones_before := game.progress.spirit_stones
	_press(KEY_K)
	assert(game.journal.active_page == "skills")
	var search := game.journal.skill_search
	var filter := game.journal.skill_filter
	assert(filter.item_count > 1)
	filter.select(1)
	filter.item_selected.emit(1)
	search.text = "不可能存在的检索"
	search.text_changed.emit(search.text)
	assert(game.journal.page_content.find_child("Skill_" + art, true, false) == null)
	_press(KEY_B)
	assert(game.journal.active_page == "bag")
	_button("BagFilter_manual").pressed.emit()
	_button("BagItem_" + manual).pressed.emit()
	assert(game.journal.selected_bag_item == manual)
	var source := game.journal.page_content.find_child("BagManualSource", true, false) as Label
	var art_label := game.journal.page_content.find_child("BagManualArt", true, false) as Label
	var reading := game.journal.page_content.find_child("BagManualReading", true, false) as Label
	assert(source != null and str(Catalog.JOBS[id].title) in source.text)
	assert(art_label != null and str(Data.SKILLS[art].name) in art_label.text)
	assert(reading != null and reading.text == Catalog.MANUALS[manual].description)
	var read := _button("ReadManual_" + manual)
	assert(not read.disabled and read.text == ("查看术法" if already_known else "研读并习得"))
	if DisplayServer.get_name() == "headless":
		read.pressed.emit()
	else:
		await process_frame
		await process_frame
		_mouse_click(read.get_global_rect().get_center())
	assert(game.journal.active_page == "skills" and game.journal.skill_selected == art)
	assert(filter.selected == 0 and search.text.is_empty())
	var card := game.journal.page_content.find_child("Skill_" + art, true, false) as Control
	assert(card != null)
	assert(not _button("Slot_%s_0" % art).disabled)
	for frame in 8:
		await process_frame
		var focused := root.gui_get_focus_owner()
		if focused == game.journal.skill_select_buttons.get(art) and game.journal.scroll.get_global_rect().intersects(card.get_global_rect()):
			break
	var focus := root.gui_get_focus_owner()
	assert(focus == game.journal.skill_select_buttons.get(art), "Manual did not focus " + art)
	assert(game.journal.scroll.get_global_rect().intersects(card.get_global_rect()),
		"%s did not scroll into view: card %s, scroll %s, offset %d" % [
			art, card.get_global_rect(), game.journal.scroll.get_global_rect(), game.journal.scroll.scroll_vertical])
	assert(game.progress.items == items_before and game.progress.slots == shortcuts_before)
	assert(game.progress.xp == xp_before and game.progress.spirit_stones == stones_before)
	assert(Progress.new(save_path).learned(art))
	if already_known:
		assert(FileAccess.get_file_as_string(save_path) == file_before)
	_close_page()
	return true

func _clear_original_frost() -> bool:
	assert(game.progress.commission_book.status("wolf_trail", game.progress.commission_facts()) == "available")
	game._ground_teleport(Catalog.DEN_POINT, 0.0)
	_press(KEY_F)
	assert(game.journal.active_page == "realm_wishes" and game.journal.wish_realm == "frost")
	_button("RealmMode_frost_normal").pressed.emit()
	assert(game.in_trial and game.active_realm == "frost")
	_defeat_all()
	assert(is_instance_valid(game.oath_chest) and not game.progress.realm_clears.has("frost"))
	_press_chest()
	assert(game.progress.realm_clears.frost == 1)
	_exit_trial()
	return true

func _accept_catalog() -> bool:
	_track_first_chapter()
	_button("ChapterTravelButton").pressed.emit()
	_press(KEY_F)
	_action(Data.Chapters.CHAPTERS.echo_01.steps[0].label)
	_close_page()
	game._ground_teleport(game._destination(),0)
	_press(KEY_F)
	for clip: String in ["听第一段","听第二段"]:
		_action(clip)
		await create_timer(2.7).timeout
	_action("选第二段")
	assert(game.progress.chapter_book.step_index("echo_01") == 1)
	_close_page()
	_commission_page()
	for id: String in Catalog.JOBS:
		_select(id)
		_button("CommissionAcceptButton").pressed.emit()
		var status := game.progress.commission_book.status(id, game.progress.commission_facts())
		assert(status in ["active", "ready"] and _button("CommissionAcceptButton").disabled)
	assert(game.progress.commission_book.status("first_bandit", game.progress.commission_facts()) == "ready")
	_close_page()
	return true

func _track_first_chapter() -> void:
	_press(KEY_L)
	_button("ChaptersButton").pressed.emit()
	assert(game.journal.active_page == "chapters")
	_button("ChapterSelect_echo_01").pressed.emit()
	_button("ChapterTrackButton").pressed.emit()
	assert(game.progress.chapter_book.tracked == "echo_01")

func _check_wolf_trail() -> bool:
	_commission_page()
	_select("wolf_trail")
	if game.progress.commission_book.tracked != "wolf_trail":
		_button("CommissionTrackButton").pressed.emit()
	assert(game.progress.commission_book.tracked == "wolf_trail")
	assert(game.progress.chapter_book.tracked.is_empty() and game.progress.chapter_book.step_index("echo_01") == 1)
	assert(game.progress.commission_destination("wolf_trail") == Catalog.HUNTER_POINT)
	assert(game.landscape.wolf_hunter is Avatar and game.landscape.wolf_hunter.skeleton != null)
	assert(game.landscape.wolf_hunter.settings.name == Catalog.HUNTER_NAME)
	_press(KEY_M)
	assert(game.journal.active_page == "map" and game.journal.target_map == Catalog.HUNTER_POINT)
	_close_page()
	game._ground_teleport(Catalog.PRINTS_POINT, 0.0)
	_press(KEY_F)
	assert(game.progress.commission_book.wolf_target().id == "hunter")
	_close_page()
	_travel_current("wolf_trail")
	assert(game._location().distance_to(Catalog.HUNTER_POINT) < 2.5)
	_press_wolf_clue("hunter")
	assert(game.progress.commission_book.wolf_target().id == "wheel")
	assert(game.wolf_clue_view.get_meta("clue_id") == "wheel")
	game._ground_teleport(Catalog.WHEEL_POINT, 0.0)
	_press_wolf_clue("wheel")
	assert(game.progress.commission_book.wolf_target().id == "prints")
	assert(_check_unrecovered_medicine_rack())
	var finished_session := game
	finished_session.queue_free()
	await finished_session.tree_exited
	_open_session()
	assert(game.progress.commission_book.tracked == "wolf_trail" and game.progress.chapter_book.step_index("echo_01") == 1)
	assert(game.progress.realm_clears.frost == 1 and game.progress.commission_book.wolf_target().id == "prints")
	_press(KEY_L)
	assert(_has_text(game.journal.page_content,"断轮下"))
	_caption_button(game.journal.page_content,"在地图上看最后一处线索").pressed.emit()
	assert(game.journal._atlas_point == Catalog.WHEEL_POINT and game.journal.target_map == Catalog.PRINTS_POINT)
	_close_page()
	assert(game.wolf_clue_view.get_meta("clue_id") == "prints")
	game._ground_teleport(Catalog.WHEEL_POINT, 0.0)
	_press(KEY_F)
	assert(game.progress.commission_book.wolf_target().id == "prints")
	_close_page()
	game._ground_teleport(Catalog.PRINTS_POINT, 0.0)
	_press_wolf_clue("prints")
	assert(game.progress.commission_book.wolf_target().id == "howl")
	_travel_current("wolf_trail")
	for frame in 10:
		if game.progress.commission_book.wolf_target().id == "frost":
			break
		await physics_frame
	assert(not game.in_trial and game.progress.commission_book.wolf_target().id == "frost")
	assert(game.progress.commission_book.status("wolf_trail", game.progress.commission_facts()) == "active")
	assert(_has_text(game.journal.page_content, Catalog.JOBS.wolf_trail.targets[3].reveal))
	_action("进入霁雪冰窟")
	assert(game.in_trial and game.active_realm == "frost")
	_defeat_all()
	assert(is_instance_valid(game.oath_chest) and game.progress.realm_clears.frost == 1)
	assert(game.progress.commission_book.wolf_target().id == "frost")
	assert(not is_instance_valid(game.wolf_medicine_rack))
	_press_chest()
	assert(game.progress.realm_clears.frost == 2 and game.progress.commission_book.wolf_target().is_empty())
	_exit_trial()
	return true

func _check_unrecovered_medicine_rack() -> bool:
	var position := game._location()
	var facing := game.yaw
	game._ground_teleport(Catalog.MEDICINE_POINT, facing)
	assert(not is_instance_valid(game.wolf_medicine_rack))
	assert(not game._near_wolf_medicine() and "晒药架" not in game._prompt())
	game._ground_teleport(position, facing)
	return true

func _check_medicine_rack(status: String) -> bool:
	var rack := game.wolf_medicine_rack
	assert(is_instance_valid(rack) and rack.is_visible_in_tree())
	var point: Vector2 = Catalog.MEDICINE_POINT
	assert(Vector2(rack.global_position.x, rack.global_position.z).distance_to(point) < 0.12)
	game._ground_teleport(point + Vector2.RIGHT * 4.8, 0.0)
	assert(not game._near_wolf_medicine() and "晒药架" not in game._prompt())
	game._ground_teleport(point, 0.0)
	assert(game._near_wolf_medicine() and game._prompt() == "F  查看晒药架")
	var before := FileAccess.get_file_as_string(save_path)
	var records := game.progress.commission_book.snapshot()
	var items := game.progress.items.duplicate()
	var xp := game.progress.xp
	var coins := game.progress.spirit_stones
	var notice := ""
	for attempt in 2:
		_press(KEY_F)
		assert(game.journal.active_page.is_empty() and game.journal.notice_label.is_visible_in_tree())
		var text := game.journal.notice_label.text
		assert("药铺" in text and "刚晒" in text)
		if attempt == 0:
			notice = text
		else:
			assert(text == notice)
		assert(game.progress.commission_book.status("wolf_trail", game.progress.commission_facts()) == status)
		assert(game.progress.commission_book.snapshot() == records)
		assert(game.progress.items == items and game.progress.xp == xp and game.progress.spirit_stones == coins)
		assert(FileAccess.get_file_as_string(save_path) == before)
	return true

func _check_reloaded_medicine_rack() -> bool:
	var cleared := game
	cleared.queue_free()
	await cleared.tree_exited
	_open_session()
	assert(_check_medicine_rack("claimed"))
	_press(KEY_F1)
	assert(game.journal.active_page == "help")
	var search := game.journal.find_child("HelpSearch", true, false) as LineEdit
	assert(search != null)
	search.text = "晒药架"
	search.text_changed.emit(search.text)
	assert(_has_text(game.journal.page_content, "晒药架"))
	_close_page()
	game.journal.travel_requested.emit("practice")
	assert(game.in_trial and not game.wolf_medicine_rack.visible and not game._near_wolf_medicine())
	_exit_trial()
	assert(game.wolf_medicine_rack.is_visible_in_tree() and game._near_wolf_medicine())
	return true

func _press_wolf_clue(id: String) -> void:
	var target := game.progress.commission_book.wolf_target()
	assert(target.id == id)
	_press(KEY_F)
	assert(game.progress.commission_book.wolf_target().id != id, "F did not register wolf clue " + id)
	assert(_has_text(game.journal.page_content, target.reveal))
	_close_page()

func _complete_courier() -> bool:
	_travel_current("courier")
	_press(KEY_F)
	_action("接取驿路传书")
	assert(game.progress.station_book.delivery_target == "forest")
	_travel_current("courier")
	_press(KEY_F)
	_action("送达驿路传书")
	return game.progress.station_book.deliveries == 1

func _complete_outfit() -> bool:
	_travel_current("outfit")
	_press(KEY_H)
	assert(game.journal.active_page == "shop")
	assert(_needs_weapon_purchase())
	var stones := game.progress.spirit_stones
	var price := Data.Equipment.price(PURCHASE_WEAPON)
	assert(stones >= price)
	game.journal.purchase_requested.emit("marsh", PURCHASE_WEAPON)
	assert(game.progress.count(PURCHASE_WEAPON) == 0 and game.progress.spirit_stones == stones and _needs_weapon_purchase())
	game.progress.spirit_stones = price - 1
	game.journal.purchase_requested.emit("forge", PURCHASE_WEAPON)
	assert(game.progress.count(PURCHASE_WEAPON) == 0 and game.progress.spirit_stones == price - 1 and _needs_weapon_purchase())
	game.progress.spirit_stones = stones
	game.progress.adjust(PURCHASE_WEAPON, 1)
	assert(_needs_weapon_purchase(), "An inventory grant counted as a completed sale")
	game.progress.adjust(PURCHASE_WEAPON, -1)
	_buy_commission_weapon()
	assert(game.progress.count(PURCHASE_WEAPON) == 1 and game.progress.spirit_stones == stones - price)
	assert(not _needs_weapon_purchase() and game.progress.commission_book.status("outfit", game.progress.commission_facts()) == "ready")
	_sell_commission_weapon()
	assert(game.progress.count(PURCHASE_WEAPON) == 0 and game.progress.spirit_stones == stones - price + int(price / 2.0))
	assert(not _needs_weapon_purchase())
	_close_page()
	game.queue_free()
	await game.tree_exited
	_open_session()
	assert(game.progress.count(PURCHASE_WEAPON) == 0 and not _needs_weapon_purchase())
	assert(game.progress.commission_book.status("outfit", game.progress.commission_facts()) == "ready")
	return true

func _check_purchase_before_acceptance() -> bool:
	var record := {"format": Progress.FORMAT, "version": Progress.SAVE_VERSION, "spirit_stones": 200,
		"defeated": 2}
	assert(Profile.write_record(record, save_path) == OK)
	_open_session()
	assert(game.progress.commission_book.status("outfit", game.progress.commission_facts()) == "available")
	assert(_needs_weapon_purchase())
	_press(KEY_H)
	_buy_commission_weapon()
	_sell_commission_weapon()
	assert(game.progress.count(PURCHASE_WEAPON) == 0)
	_close_page()
	game.queue_free()
	await game.tree_exited
	_open_session()
	assert(game.progress.count(PURCHASE_WEAPON) == 0 and not _needs_weapon_purchase())
	_commission_page()
	_select("outfit")
	assert(not _button("CommissionAcceptButton").disabled)
	_button("CommissionAcceptButton").pressed.emit()
	assert(_claim("outfit"))
	game.queue_free()
	await game.tree_exited
	return true

func _check_purchase_record_validation() -> bool:
	var record := {"format": Progress.FORMAT, "version": Progress.SAVE_VERSION,
		"items": {"ridge_saber": 1},
		"weapon_purchases": [PURCHASE_WEAPON, PURCHASE_WEAPON, "ghost", "blade", "pill", "abyss_moon", 77]}
	assert(Profile.write_record(record, save_path) == OK)
	var loaded := Progress.new(save_path)
	assert(loaded.count(PURCHASE_WEAPON) == 0 and loaded.count("ridge_saber") == 1)
	assert(loaded.commission_facts().buy == {PURCHASE_WEAPON: 1})
	assert(loaded.save() == OK)
	return Profile.read_record(save_path).weapon_purchases == [PURCHASE_WEAPON]

func _needs_weapon_purchase() -> bool:
	return game.progress.commission_book.current("outfit", game.progress.commission_facts()).get("event", "") == "buy"

func _buy_commission_weapon() -> void:
	_button("ShopSelect_" + PURCHASE_WEAPON).pressed.emit()
	var buy := _button("Buy_" + PURCHASE_WEAPON)
	assert(not buy.disabled)
	buy.pressed.emit()

func _sell_commission_weapon() -> void:
	_button("ShopSelect_" + PURCHASE_WEAPON).pressed.emit()
	var sell := _button("Sell_" + PURCHASE_WEAPON)
	assert(not sell.disabled)
	sell.pressed.emit()

func _complete_ink_trail() -> bool:
	_travel_current("ink_trail")
	_press(KEY_F)
	_action("拓印古碑")
	assert("archive" in game.progress.field_rubbings)
	_close_page()
	_travel_current("ink_trail")
	_press(KEY_F)
	_action("揭下巡猎悬赏")
	var camp := game.progress.station_book.bounty_camp
	assert(not camp.is_empty())
	_travel_current("ink_trail")
	game.station_patrols.refresh(game._location())
	for enemy in game.station_patrols.enemies.duplicate():
		if enemy.station_camp == camp:
			game._hit(enemy, 9999)
	assert(game.progress.station_book.bounty_kills == 2)
	_travel_current("ink_trail")
	_press(KEY_F)
	_action("结算驿站巡猎")
	return game.progress.station_book.bounties == 1

func _claim(id: String) -> bool:
	_commission_page()
	_select(id)
	var job: Dictionary = Catalog.JOBS[id]
	assert(game.progress.commission_book.status(id, game.progress.commission_facts()) == "ready", "Commission not ready: " + id)
	assert(not _has_text(game.journal.page_content, job.ending))
	var coins := game.progress.spirit_stones
	var xp := game.progress.xp
	var ore := game.progress.count(Data.Equipment.ORE)
	var manual := ""
	if NAMED_MANUALS.has(id):
		manual = NAMED_MANUALS[id][0]
		assert(game.progress.count(manual) == 0 and _check_manual_preview(id))
	_button("CommissionClaimButton").pressed.emit()
	assert(game.progress.spirit_stones == coins + int(job.stones) and game.progress.xp == xp + int(job.xp))
	assert(game.progress.count(Data.Equipment.ORE) == ore + Data.COMMISSION_ORE)
	if not manual.is_empty():
		assert(game.progress.count(manual) == 1)
	assert(game.progress.commission_book.status(id, game.progress.commission_facts()) == "claimed")
	assert(_has_text(game.journal.page_content, job.ending) and _button("CommissionClaimButton").disabled)
	game.journal.commission_claim_requested.emit(id)
	assert(game.progress.spirit_stones == coins + int(job.stones) and game.progress.xp == xp + int(job.xp))
	if not manual.is_empty():
		assert(game.progress.count(manual) == 1)
	_close_page()
	return true

func _travel_current(id: String) -> void:
	_commission_page()
	_select(id)
	var travel := _button("CommissionTravelButton")
	assert(not travel.disabled, "No travel action for " + id)
	travel.pressed.emit()
	assert(game.journal.active_page.is_empty())

func _clear_and_claim_realm(id: String) -> void:
	assert(game.in_trial and game.active_realm == id and game.oath_id.is_empty())
	assert(not game.progress.realm_clears.has(id))
	_defeat_all()
	assert(is_instance_valid(game.oath_chest) and not game.progress.realm_clears.has(id))
	_press_chest()
	assert(game.progress.realm_clears[id] == 1)
	_exit_trial()

func _defeat_all() -> void:
	assert(not game.enemies.is_empty())
	for enemy in game.enemies.duplicate():
		game._hit(enemy, 9999)
	assert(game.enemies.is_empty())

func _press_chest() -> void:
	assert(is_instance_valid(game.oath_chest))
	game._teleport(game.oath_chest.position + Vector3.UP * 0.2, 0.0)
	_press(KEY_F)
	assert(game.oath_chest == null)

func _exit_trial() -> void:
	game._teleport(Data.TRIAL_EXIT + Vector3.UP * 0.2, 0.0)
	_press(KEY_F)
	assert(not game.in_trial)

func _commission_page() -> void:
	if game.journal.active_page != "commissions":
		_press(KEY_L)
		assert(game.journal.active_page == "quest")
		_button("CommissionsButton").pressed.emit()
	assert(game.journal.active_page == "commissions")

func _select(id: String) -> void:
	var choice := _button("CommissionSelect_" + id)
	choice.pressed.emit()
	assert(game.journal.selected_commission == id)

func _open_session() -> void:
	game = Session.new()
	game.profile_path = profile_path
	game.character_data = Profile.defaults()
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(game)

func _press(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = true
	root.push_input(event)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event)

func _mouse_click(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion, true)
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.global_position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		root.push_input(event, true)

func _close_page() -> void:
	if not game.journal.active_page.is_empty():
		_press(KEY_ESCAPE)
	assert(game.journal.active_page.is_empty())

func _button(node_name: String) -> Button:
	var button := game.journal.page_content.find_child(node_name, true, false) as Button
	assert(button != null, "Missing button " + node_name)
	return button

func _action(caption: String) -> void:
	assert(game.journal.active_page == "dialogue")
	var choice := _caption_button(game.journal.page_content, caption)
	assert(choice != null and not choice.disabled, "Missing dialogue action " + caption)
	choice.pressed.emit()

func _caption_button(parent: Node, caption: String) -> Button:
	for child in parent.get_children():
		if child is Button and child.text == caption:
			return child
		var choice := _caption_button(child, caption)
		if choice != null:
			return choice
	return null

func _has_text(parent: Node, caption: String) -> bool:
	for child in parent.get_children():
		if child is Label and caption in child.text:
			return true
		if _has_text(child, caption):
			return true
	return false
