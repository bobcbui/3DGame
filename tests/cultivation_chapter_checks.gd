extends SceneTree

const Data := preload("res://games/cultivation/cultivation_data.gd")
const Enemy := preload("res://games/cultivation/cultivation_enemy.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Progress := preload("res://games/cultivation/cultivation_progress.gd")
const Session := preload("res://games/cultivation/cultivation_session.gd")
const MANUAL_REWARDS := {
	"echo_03": ["manual_sandseal", "sandseal"],
	"echo_04": ["manual_hushbell", "hushbell"],
	"echo_05": ["manual_mirrorleaf", "mirrorleaf"],
	"echo_06": ["manual_hearth", "hearth"],
}

var profile_path := "user://cultivation_chapter_check_%d.json" % OS.get_process_id()
var save_path := profile_path.get_basename() + ".cultivation.json"
var game: Session
var tested_steps := 0

func _initialize() -> void:
	create_timer(60).timeout.connect(func():
		DirAccess.remove_absolute(save_path)
		push_error("Cultivation chapter checks did not complete")
		quit(1)
	)
	call_deferred("_check")

func _check() -> void:
	assert(Profile.write_record({"format": Progress.FORMAT, "version": 10, "travel_marker": "way_watch"}, save_path) == OK)
	_open_session()
	assert(game.progress.travel_marker == "way_watch")
	assert(game.progress.stage == Data.Quest.ARRIVAL)
	assert(game.progress.chapter_book.tracked.is_empty())
	_check_unclaimed_manuals()
	_check_chapter_entry()
	_preclear_thunder()
	for id: String in Data.Chapters.CHAPTERS:
		assert(await _check_chapter(id))
		await process_frame
	assert(tested_steps == 45)
	var record := Profile.read_record(save_path)
	assert(int(record.version) >= 11 and record.travel_marker == "way_watch")
	var saved := Progress.new(save_path)
	assert(saved.chapter_book.tracked.is_empty() and saved.realm_clears.size() == 9)
	assert(saved.stage == Data.Quest.ARRIVAL)
	for id: String in Data.Chapters.CHAPTERS:
		assert(saved.chapter_book.is_claimed(id) and saved.chapter_book.step_index(id) == 5)
		for step: Dictionary in Data.Chapters.CHAPTERS[id].steps:
			if step.event == "clear":
				assert(saved.realm_clears[step.site] == 1)
	for reward: Array in MANUAL_REWARDS.values():
		assert(saved.count(reward[0]) == 1)
	game.queue_free()
	await game.tree_exited
	assert(await _check_legacy_manuals())
	assert(DirAccess.remove_absolute(save_path) == OK)
	print("MORPH_CULTIVATION_CHAPTERS_OK")
	quit()

func _check_chapter_entry() -> void:
	_chapter_page()
	for id: String in Data.Chapters.CHAPTERS:
		var pick := _named_button("ChapterSelect_" + id)
		assert(pick != null and not pick.disabled)
	_select_chapter("echo_09")
	assert(_named_button("ChapterClaimButton").disabled)
	assert(_named_button("ChapterTravelButton").disabled == false)
	_named_button("ChapterTrackButton").pressed.emit()
	assert(game.progress.chapter_book.tracked == "echo_09")
	assert(game._destination() == Data.site("way_south").point)
	_press(KEY_M)
	assert(game.journal.active_page == "map")
	_press(KEY_F1)
	assert(game.journal.active_page == "help")
	var search := game.journal.find_child("HelpSearch", true, false) as LineEdit
	assert(search != null)
	search.text = "四野回声"
	search.text_changed.emit(search.text)
	assert(_has_text(game.journal.page_content, "四野回声 · 九章主线"))
	search.text = "章节助攻"
	search.text_changed.emit(search.text)
	assert(_has_text(game.journal.page_content, "联机巡猎与助攻"))
	_press(KEY_M)
	assert(game.journal.active_page == "help")
	_press(KEY_F1)
	assert(game.journal.active_page.is_empty())
	_chapter_page()
	assert(game.journal.selected_chapter == "echo_09")
	_named_button("ChapterTrackButton").pressed.emit()
	assert(game.progress.chapter_book.tracked.is_empty())
	_press(KEY_ESCAPE)

func _check_unclaimed_manuals() -> void:
	_press(KEY_B)
	_named_button("BagFilter_manual").pressed.emit()
	for id: String in MANUAL_REWARDS:
		var reward: Array = MANUAL_REWARDS[id]
		assert(Data.Chapters.manual_for_chapter(id) == reward[0])
		assert(game.progress.count(reward[0]) == 0 and _named_button("BagItem_" + reward[0]) == null)
	_press(KEY_K)
	assert(game.journal.active_page == "skills")
	for reward: Array in MANUAL_REWARDS.values():
		assert(game.progress.learned(reward[1]), "Legacy profiles retain their previously accessible arts")
	_press(KEY_ESCAPE)

func _preclear_thunder() -> void:
	_press(KEY_G)
	_named_button("RealmMode_thunder_normal").pressed.emit()
	assert(game.in_trial and game.active_realm == "thunder")
	_defeat_all()
	assert(is_instance_valid(game.oath_chest) and not game.progress.realm_clears.has("thunder"))
	game._teleport(game.oath_chest.position + Vector3.UP * 0.2, 0.0)
	_press(KEY_F)
	assert(not game.in_trial and game.progress.realm_clears.thunder == 1 and game.oath_chest == null)

func _check_chapter(id: String) -> bool:
	_chapter_page()
	_select_chapter(id)
	_named_button("ChapterTrackButton").pressed.emit()
	assert(game.progress.chapter_book.tracked == id)
	var chapter: Dictionary = Data.Chapters.CHAPTERS[id]
	assert(not _has_text(game.journal.page_content, chapter.ending))
	for index: int in chapter.steps.size():
		var step: Dictionary = chapter.steps[index]
		# Chapter two's ordinary realm clear was earned before choosing this story.
		if id == "echo_02" and step.site == "thunder":
			assert(game.progress.chapter_book.step_index(id) == index + 1 and game.progress.realm_clears.thunder == 1)
			tested_steps += 1
			continue
		assert(game.progress.chapter_book.current() == step, "%s step %d is out of order" % [id, index])
		_travel_to_current(id)
		match step.event:
			"visit": assert(await _check_visit(step))
			"seal": assert(_check_seal(id, index, step))
			"hunt": assert(await _check_hunt(id, index, step))
			"clear": assert(_check_realm_clear(id, index, step))
		var next := index + 2 if id == "echo_02" and index == 2 else index + 1
		assert(game.progress.chapter_book.step_index(id) == next)
		tested_steps += 1
		await process_frame
	if id == "echo_01":
		_check_ready_chapter_link(id)
	else:
		_chapter_page()
	assert(game.journal.selected_chapter == id and game.progress.chapter_book.current().is_empty())
	assert(not _has_text(game.journal.page_content, chapter.ending))
	var manual := ""
	if MANUAL_REWARDS.has(id):
		manual = MANUAL_REWARDS[id][0]
		assert(game.progress.count(manual) == 0)
		assert(_manual_reward_text().begins_with("另赠 ") and Data.ITEMS[manual][0] in _manual_reward_text())
	var before_xp := game.progress.xp
	var before_stones := game.progress.spirit_stones
	var ore_before := game.progress.count(Data.Equipment.ORE)
	_named_button("ChapterClaimButton").pressed.emit()
	assert(game.progress.count(Data.Equipment.ORE) == ore_before + Data.CHAPTER_ORE)
	assert(game.progress.chapter_book.is_claimed(id) and game.progress.chapter_book.tracked.is_empty())
	assert(game.progress.xp == before_xp + int(chapter.xp) and game.progress.spirit_stones == before_stones + int(chapter.stones))
	assert(_has_text(game.journal.page_content, chapter.ending))
	assert(_named_button("ChapterClaimButton").disabled)
	if not manual.is_empty():
		assert(game.progress.count(manual) == 1)
		assert(_manual_reward_text().begins_with("秘笈已入背包") and Data.ITEMS[manual][0] in _manual_reward_text())
	game.journal.chapter_claim_requested.emit(id)
	assert(game.progress.xp == before_xp + int(chapter.xp) and game.progress.spirit_stones == before_stones + int(chapter.stones))
	if id == "echo_01":
		assert(not game.journal.find_child("QuestReadyBadge", true, false).visible)
		_press(KEY_L)
		assert(game.journal.active_page == "quest" and game.journal.page_content.find_child("QuestRewardsCard", true, false) == null)
	_press(KEY_ESCAPE)
	if not manual.is_empty():
		assert(game.progress.count(manual) == 1 and await _read_chapter_manual(id))
	return true

func _manual_reward_text() -> String:
	var label := game.journal.page_content.find_child("ChapterManualReward", true, false) as Label
	assert(label != null and label.is_visible_in_tree())
	return label.text

func _read_chapter_manual(id: String) -> bool:
	var reward: Array = MANUAL_REWARDS[id]
	var manual: String = reward[0]
	var art: String = reward[1]
	var saved := FileAccess.get_file_as_string(save_path)
	var slots := game.progress.slots.duplicate()
	var xp := game.progress.xp
	_press(KEY_K)
	var filter := game.journal.skill_filter
	var search := game.journal.skill_search
	filter.select(1)
	filter.item_selected.emit(1)
	search.text = "不可能存在的章末术法"
	search.text_changed.emit(search.text)
	_press(KEY_B)
	_named_button("BagFilter_manual").pressed.emit()
	_named_button("BagItem_" + manual).pressed.emit()
	var source := game.journal.page_content.find_child("BagManualSource", true, false) as Label
	var link := game.journal.page_content.find_child("BagManualArt", true, false) as Label
	var reading := game.journal.page_content.find_child("BagManualReading", true, false) as Label
	assert(source != null and str(Data.Chapters.CHAPTERS[id].title) in source.text)
	assert(link != null and str(Data.SKILLS[art].name) in link.text)
	assert(reading != null and reading.text == Data.READING_MANUALS[manual].description)
	var read := _named_button("ReadManual_" + manual)
	assert(read != null and not read.disabled)
	read.pressed.emit()
	assert(game.journal.active_page == "skills" and game.journal.skill_selected == art)
	assert(filter.selected == 0 and search.text.is_empty())
	var card := game.journal.page_content.find_child("Skill_" + art, true, false) as Control
	assert(card != null and not _named_button("Slot_%s_0" % art).disabled)
	for frame in 8:
		await process_frame
		var focused := root.gui_get_focus_owner()
		if focused == game.journal.skill_select_buttons.get(art) and game.journal.scroll.get_global_rect().intersects(card.get_global_rect()):
			break
	var focus := root.gui_get_focus_owner()
	assert(focus == game.journal.skill_select_buttons.get(art))
	assert(game.journal.scroll.get_global_rect().intersects(card.get_global_rect()))
	assert(game.progress.count(manual) == 1 and game.progress.xp == xp and game.progress.slots == slots)
	assert(FileAccess.get_file_as_string(save_path) == saved, "Reading the chapter manual changed its save")
	_press(KEY_ESCAPE)
	return true

func _check_legacy_manuals() -> bool:
	var history := {"echo_03": {"step": 5, "claimed": true}, "echo_04": {"step": 5, "claimed": true},
		"echo_05": {"step": 5, "claimed": false}, "echo_06": {"step": 4, "claimed": true},
		"echo_01": {"step": 2, "count": 1, "claimed": false}}
	var record := {"format": Progress.FORMAT, "version": 21, "xp": 32, "spirit_stones": 27, "defeated": 1,
		"chapter_book": {"records": history}, "items": {"manual_hushbell": 92, "manual_mirrorleaf": 8, "manual_hearth": 1},
		"station_book": {"foes_defeated": 3}}
	assert(Profile.write_record(record, save_path) == OK)
	_open_session()
	assert(game.progress.count("manual_sandseal") == 1 and game.progress.count("manual_hushbell") == 1)
	assert(game.progress.count("manual_mirrorleaf") == 0 and game.progress.count("manual_hearth") == 0)
	assert(game.progress.xp == 32 and game.progress.spirit_stones == 27)
	assert(game.progress.station_book.foes_defeated == 8 and game.progress.commission_facts().defeat == 9)
	assert(game.progress.chapter_book.step_count("echo_01") == 1)
	assert(await _read_chapter_manual("echo_03"))
	_chapter_page()
	_select_chapter("echo_05")
	var chapter: Dictionary = Data.Chapters.CHAPTERS.echo_05
	assert(not _named_button("ChapterClaimButton").disabled)
	assert(Data.ITEMS.manual_mirrorleaf[0] in _manual_reward_text())
	_named_button("ChapterClaimButton").pressed.emit()
	assert(game.progress.count("manual_mirrorleaf") == 1)
	assert(game.progress.xp == 32 + int(chapter.xp) and game.progress.spirit_stones == 27 + int(chapter.stones))
	game.journal.chapter_claim_requested.emit("echo_05")
	assert(game.progress.count("manual_mirrorleaf") == 1)
	var reloaded := Progress.new(save_path)
	assert(reloaded.station_book.foes_defeated == 8 and reloaded.commission_facts().defeat == 9)
	assert(reloaded.count("manual_sandseal") == 1 and reloaded.count("manual_hushbell") == 1)
	assert(reloaded.count("manual_mirrorleaf") == 1 and reloaded.count("manual_hearth") == 0)
	_press(KEY_ESCAPE)
	return true

func _check_ready_chapter_link(id: String) -> void:
	var badge := game.journal.find_child("QuestReadyBadge", true, false) as Control
	var count := badge.find_child("QuestReadyCount", true, false) as Label
	assert(badge.visible and count.text == "1")
	assert(game.progress.chapter_book.select("echo_09"))
	game._commit()
	var xp := game.progress.xp
	var stones := game.progress.spirit_stones
	_press(KEY_L)
	assert(game.journal.active_page == "quest" and _has_text(game.journal.page_content, "待领取 1"))
	var link := _named_button("QuestReadyChapter_" + id)
	assert(link != null and not link.disabled)
	link.pressed.emit()
	assert(game.journal.active_page == "chapters" and game.journal.selected_chapter == id)
	assert(not _named_button("ChapterClaimButton").disabled and game.progress.chapter_book.tracked == "echo_09")
	assert(game.progress.xp == xp and game.progress.spirit_stones == stones and not game.progress.chapter_book.is_claimed(id))
	assert(game.progress.chapter_book.select(id))
	game._commit()

func _check_visit(step: Dictionary) -> bool:
	# Chapter travel leaves the player near the right actor, in range to interact without repositioning.
	_press(KEY_F)
	assert(game.journal.active_page == "dialogue", "No NPC dialogue at %s" % step.site)
	var topic := _button_with_text(game.journal.page_content, step.label)
	assert(topic != null, "No chapter topic at %s" % step.site)
	topic.pressed.emit()
	if game.quest_interactions.hearing():
		assert(Progress.new(save_path).bell_witness)
		_press(KEY_F)
		game._ground_teleport(game._destination(),0)
		_press(KEY_F)
		for caption: String in ["听第一段","听第二段"]:
			_button_with_text(game.journal.page_content,caption).pressed.emit()
			await create_timer(2.7).timeout
		_button_with_text(game.journal.page_content,"选第一段").pressed.emit()
		assert(game.quest_interactions.hearing())
		_button_with_text(game.journal.page_content,"选第二段").pressed.emit()
	assert(_has_text(game.journal.page_content, step.reveal))
	_press(KEY_F)
	assert(game.journal.active_page.is_empty())
	return true

func _check_seal(id: String, index: int, step: Dictionary) -> bool:
	var goal := Data.Chapters.goal(step)
	assert(goal == 3)
	var previous_points: Array[Vector2] = []
	for count in goal:
		var point := game._destination()
		assert(point not in previous_points and is_instance_valid(game.chapter_view))
		previous_points.append(point)
		game._ground_teleport(point, 0.0)
		if count == 0:
			_press(KEY_M)
			_press(KEY_F)
			assert(game.progress.chapter_book.step_count(id) == 0)
			_press(KEY_ESCAPE)
		_press(KEY_F)
		if id=="echo_02":
			match count:
				0:
					assert(game.chapter_view.has_node("SignalLens/RotatingLens") and Progress.new(save_path).lamp_turn==1)
					_press(KEY_F)
					assert(game.progress.lamp_turn==2)
					_press(KEY_F)
				1:
					assert(game.journal.page_title.text=="对岸的水影")
					_press(KEY_F)
				2:
					_button_with_text(game.journal.page_content,"石台上的暖火").pressed.emit()
					assert(game.progress.chapter_book.step_count(id)==2)
					_button_with_text(game.journal.page_content,"水面拉长的青光").pressed.emit()
		if count + 1 < goal:
			assert(game.progress.chapter_book.step_index(id) == index and game.progress.chapter_book.step_count(id) == count + 1)
			_press(KEY_F)
			assert(game.progress.chapter_book.step_count(id) == count + 1)
	return true

func _check_hunt(id: String, index: int, step: Dictionary) -> bool:
	var camp := Data.Stations.nearest_camp(Data.site(step.site).point)
	var point: Vector2 = Data.Stations.CAMPS[camp].point + Session.CAMP_APPROACH
	assert(game._location().is_equal_approx(point) and game._destination() == point)
	assert(is_instance_valid(game.chapter_view))
	var guards := _camp_guards(camp)
	assert(guards.size() == 2 and game.enemies.is_empty())
	_press(KEY_F)
	assert("章目巡猎" in game.journal.notice_label.text and _camp_guards(camp) == guards)
	var defeats: int = game.progress.commission_facts().defeat
	game._hit(guards[0], 9999)
	assert(_camp_guards(camp).size() == 1 and game.progress.chapter_book.step_count(id) == 1)
	assert(game.progress.commission_facts().defeat == defeats + 1)
	if id == "echo_01":
		var other_camp := "station_camp_05"
		assert(other_camp != camp)
		game._arrive_at_camp(other_camp)
		var other_guards := _camp_guards(other_camp)
		assert(not other_guards.is_empty())
		game._hit(other_guards[0], 9999)
		defeats += 1
		assert(game.progress.commission_facts().defeat == defeats + 1 and game.progress.chapter_book.step_count(id) == 1)
		var finished_session := game
		finished_session.queue_free()
		await finished_session.tree_exited
		_open_session()
		assert(game.progress.chapter_book.tracked == id and game.progress.chapter_book.step_index(id) == index)
		assert(game.progress.chapter_book.step_count(id) == 1)
		_travel_to_current(id)
		assert(game._location().is_equal_approx(point) and game.progress.commission_facts().defeat == defeats + 1)
	var remaining := _camp_guards(camp)
	assert(not remaining.is_empty())
	game._hit(remaining[0], 9999)
	assert(game.progress.chapter_book.step_index(id) == index + 1)
	assert(game.progress.commission_facts().defeat == defeats + 2 and game.enemies.is_empty())
	return true

func _camp_guards(camp: String) -> Array[Enemy]:
	return game.station_patrols.enemies.filter(func(foe: Enemy): return foe.station_camp == camp)

func _check_realm_clear(id: String, index: int, step: Dictionary) -> bool:
	assert(game.in_trial and game.active_realm == step.site and game.oath_id.is_empty())
	assert(not game.progress.realm_clears.has(step.site) and not game.enemies.is_empty())
	var before := game.progress.count("stone")
	_defeat_all()
	assert(is_instance_valid(game.oath_chest))
	assert(game.progress.chapter_book.step_index(id) == index and not game.progress.realm_clears.has(step.site))
	if id == "echo_01":
		_exit_trial()
		assert(game.oath_chest == null and not game.progress.realm_clears.has(step.site))
		assert(game.progress.chapter_book.step_index(id) == index)
		_travel_to_current(id)
		_defeat_all()
	assert(is_instance_valid(game.oath_chest))
	game._teleport(game.oath_chest.position + Vector3.UP * 0.2, 0.0)
	_press(KEY_F)
	assert(not game.in_trial and game.oath_chest == null and game.progress.realm_clears[step.site] == 1)
	assert(game.progress.count("stone") == before + 1)
	return true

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

func _chapter_page() -> void:
	_press(KEY_L)
	assert(game.journal.active_page == "quest")
	_named_button("ChaptersButton").pressed.emit()
	assert(game.journal.active_page == "chapters")

func _select_chapter(id: String) -> void:
	_named_button("ChapterSelect_" + id).pressed.emit()
	assert(game.journal.selected_chapter == id)

func _travel_to_current(id: String) -> void:
	if game.journal.active_page != "chapters":
		_chapter_page()
	assert(game.journal.selected_chapter == id and game.journal.active_page == "chapters")
	_named_button("ChapterTravelButton").pressed.emit()
	assert(game.journal.active_page.is_empty())

func _exit_trial() -> void:
	game._teleport(Data.TRIAL_EXIT + Vector3.UP * 0.2, 0.0)
	_press(KEY_F)
	assert(not game.in_trial)

func _defeat_all() -> void:
	for enemy in game.enemies.duplicate():
		game._hit(enemy, 9999)
	assert(game.enemies.is_empty())

func _named_button(node_name: String) -> Button:
	return game.journal.page_content.find_child(node_name, true, false) as Button

func _button_with_text(parent: Node, text: String) -> Button:
	for child in parent.get_children():
		if child is Button and child.text == text:
			return child
		var found := _button_with_text(child, text)
		if found != null:
			return found
	return null

func _has_text(parent: Node, text: String) -> bool:
	for child in parent.get_children():
		if child is Label and text in child.text:
			return true
		if _has_text(child, text):
			return true
	return false
