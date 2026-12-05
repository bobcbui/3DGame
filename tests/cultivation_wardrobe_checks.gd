extends SceneTree

const Data := preload("res://games/cultivation/cultivation_data.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Progress := preload("res://games/cultivation/cultivation_progress.gd")
const Session := preload("res://games/cultivation/cultivation_session.gd")
const WardrobePanel := preload("res://games/cultivation/cultivation_wardrobe_panel.gd")
const StarterView := preload("res://games/cultivation/cultivation_wardrobe_starter_view.gd")
const Wardrobe := Data.Wardrobe

var profile_path := "user://cultivation_wardrobe_check_%d.json" % OS.get_process_id()
var save_path := profile_path.get_basename() + ".cultivation.json"
var base_profile := Profile.validate({"name": "雾溪七", "bangs": 2, "face_width": 73.0, "chin": 64.0,
	"brow": 28.0, "hair_length": 82.0, "hair_color": "#423c6e", "eye_color": "#576a82"})
var game: Session
var preset_outfits: Array[Dictionary] = []
const PRESET_NAMES := ["夜山记", "采风录", "折枝"]

func _initialize() -> void:
	create_timer(60).timeout.connect(func():
		DirAccess.remove_absolute(save_path)
		push_error("Cultivation wardrobe checks did not complete")
		quit(1)
	)
	call_deferred("_check")

func _check() -> void:
	assert(_check_legacy())
	_open_session()
	assert(_check_entry())
	assert(_check_draft_guards())
	assert(_check_morph_and_undo())
	assert(_check_presets())
	_earn_drop("frost", "frost_crown")
	_earn_drop("bell", "star_bells")
	assert(_check_effects_and_mantle())
	assert(await _check_reload())
	assert(DirAccess.remove_absolute(save_path) == OK)
	print("MORPH_CULTIVATION_WARDROBE_OK")
	quit()

func _check_legacy() -> bool:
	assert(Wardrobe.ITEMS.has("huawu_robe") and Wardrobe.ITEMS.size() == 30 and Wardrobe.STARTER.size() == 14 and Wardrobe.PRESET_SLOTS == 3)
	assert(Wardrobe.SLOTS == ["head", "hair", "face", "robe", "waist", "back"])
	assert(Profile.write_record({"format": Progress.FORMAT, "version": 14, "items": {"pill": 1},
		"wish_book": {"tokens": {"frost": 2}}, "wardrobe_presets": {}}, save_path) == OK)
	var former := Progress.new(save_path)
	assert(_starter_inventory(former) and former.count("pill") == 1 and former.wish_book.balance("frost") == 2)
	assert(former.wardrobe_outfit().is_empty() and former.wardrobe_presets.is_empty())
	assert(Profile.write_record({"format": Progress.FORMAT, "version": 14,
		"items": {"frost_crown": 1, "sealed_mantle": 1}, "wish_outfits": {"head": "frost_crown"},
		"equipped_mantle": "sealed_mantle"}, save_path) == OK)
	former = Progress.new(save_path)
	assert(former.count("frost_crown") == 1 and former.count("star_bells") == 0)
	assert(former.wardrobe_outfit() == {"head": "frost_crown", "back": "sealed_mantle"})
	assert(former.equipped_mantle == "sealed_mantle" and former.wardrobe_muted.is_empty())
	return DirAccess.remove_absolute(save_path) == OK

func _starter_inventory(progress: Progress) -> bool:
	var owned := 0
	for id: String in Wardrobe.ITEMS:
		var unlocked := id in Wardrobe.STARTER
		assert(progress.count(id) == int(unlocked), "Unexpected starting wardrobe item " + id)
		owned += int(unlocked)
	return owned == 14

func _check_entry() -> bool:
	assert(_starter_inventory(game.progress))
	_press(KEY_B)
	assert(game.journal.active_page == "bag")
	_click("WardrobeButton")
	var panel := _panel()
	assert(panel.preview.scene.avatar != game.character and panel.preview.scene.avatar.settings == base_profile)
	assert(panel.preview.scene.avatar.skeleton != game.character.skeleton)
	for slot: String in Wardrobe.SLOTS:
		_click("WardrobeSlot_" + slot)
		assert(panel.selected_slot == slot)
		for id: String in Wardrobe.ITEMS:
			var choice := _button("WardrobeItem_" + id)
			assert(choice != null and choice.visible == (Wardrobe.ITEMS[id].slot == slot))
			assert(("已拥有" in choice.text) == (id in Wardrobe.STARTER))
	_press(KEY_F1)
	assert(game.journal.active_page == "help" and not is_instance_valid(game.journal.wardrobe_panel))
	var search := game.journal.find_child("HelpSearch", true, false) as LineEdit
	search.text = "衣橱"
	search.text_changed.emit(search.text)
	assert(_has_label("试穿") and _has_label("搭配"))
	_press(KEY_Y)
	assert(game.journal.active_page == "help")
	_press(KEY_F1)
	_open_wardrobe()
	return true

func _check_draft_guards() -> bool:
	var panel := _panel()
	_stage("frost_crown")
	assert(panel.draft.head == "frost_crown" and game.progress.wardrobe_outfit().is_empty())
	assert(panel.preview.dresser.views.has("head") and panel.preview.dresser.effect_views.has("head"))
	assert(_has_label("获取条件") and _has_label("霁雪冰窟") and _button("WardrobeApplyButton").disabled)
	assert(game.wardrobe_view.views.is_empty() and game.character.settings == base_profile)
	game.journal.wardrobe_apply_requested.emit({"head": "frost_crown", "waist": "jade_charm"})
	game.journal.wardrobe_apply_requested.emit({"head": "cloud_robe"})
	game.journal.wardrobe_save_requested.emit(0, "未获得", panel.draft)
	game.journal.wardrobe_save_requested.emit(3, "越界", {"waist": "jade_charm"})
	assert(game.progress.wardrobe_outfit().is_empty() and game.progress.wardrobe_presets.is_empty())
	var original_angle := panel.preview.orbit
	var initial_camera_span := panel.preview.scene.camera.size
	_click("WardrobeRotateLeft")
	assert(not is_equal_approx(panel.preview.orbit, original_angle))
	_click("WardrobeResetView")
	assert(is_equal_approx(panel.preview.orbit, original_angle))
	_click("WardrobeFocusButton")
	assert(panel.preview.scene.camera.size < initial_camera_span)
	_click("WardrobeFocusButton")
	assert(is_equal_approx(panel.preview.scene.camera.size, initial_camera_span))
	_click("WardrobeResetDraftButton")
	assert(panel.draft.is_empty() and panel.preview.dresser.views.is_empty())
	return true

func _check_morph_and_undo() -> bool:
	var panel := _panel()
	var live_skeleton := game.character.skeleton
	var preview_skeleton := panel.preview.scene.avatar.skeleton
	_stage("silver_flow")
	_stage("cloud_robe")
	assert(panel.preview.scene.avatar.skeleton == preview_skeleton)
	assert(panel.preview.scene.avatar.settings == base_profile.merged(StarterView.HAIR_PROFILES.silver_flow, true))
	assert(game.character.settings == base_profile and game.progress.wardrobe_outfit().is_empty())
	_click("WardrobeApplyButton")
	assert(game.progress.wardrobe_outfit() == {"hair": "silver_flow", "robe": "cloud_robe"})
	assert(game.character.skeleton == live_skeleton and game.character_data == base_profile)
	assert(game.character.settings == base_profile.merged(StarterView.HAIR_PROFILES.silver_flow, true))
	assert(game.wardrobe_view.views.hair.get_parent() == live_skeleton and game.wardrobe_view.views.robe.get_parent() == live_skeleton)
	_click("WardrobeUndoButton")
	assert(game.progress.wardrobe_outfit().is_empty() and panel.draft.is_empty() and game.wardrobe_view.views.is_empty())
	assert(game.character.skeleton == live_skeleton and game.character.settings == base_profile)
	_stage("auburn_braid")
	_click("WardrobeClearSlot")
	assert(panel.preview.scene.avatar.settings == base_profile and panel.draft.is_empty())
	_stage("jade_pin")
	_press(KEY_Y)
	assert(game.journal.active_page.is_empty() and not is_instance_valid(game.journal.wardrobe_panel))
	_open_wardrobe()
	assert(_panel() != panel and _panel().draft.is_empty() and game.progress.wardrobe_outfit().is_empty())
	return true

func _check_presets() -> bool:
	var panel := _panel()
	_click("WardrobeSetsTab")
	var captions := Wardrobe.LOOKS.keys()
	assert(captions == ["夜泊行旅", "采药归来", "星灯照雪"])
	for index in Wardrobe.PRESET_SLOTS:
		assert(_button("WardrobeLook_%d" % index).text == captions[index])
		assert(_button("WardrobePresetPreview_%d" % index).disabled)
	_click("WardrobeLook_0")
	assert(panel.draft == Wardrobe.LOOKS[captions[0]] and game.progress.wardrobe_outfit().is_empty())
	var name_field := _preset_field(0)
	name_field.grab_focus()
	assert(game.journal.is_editing_wardrobe_name())
	_press(KEY_Y, "y")
	assert(game.journal.active_page == "wardrobe" and name_field.text == "y")
	name_field.release_focus()
	_save_preset(0)
	assert(game.progress.wardrobe_outfit().is_empty())
	_click("WardrobeLook_1")
	assert(panel.draft == Wardrobe.LOOKS[captions[1]])
	_click("WardrobeApplyButton")
	_save_preset(1)
	_click("WardrobeLook_2")
	assert(panel.draft == Wardrobe.LOOKS[captions[2]] and panel.preview.dresser.views.size() == 6)
	assert(_button("WardrobeApplyButton").disabled and panel.preview.dresser.effect_views.size() == 5)
	_set_preset_name(2, PRESET_NAMES[2])
	assert(_button("WardrobePresetSave_2").disabled)
	_click("WardrobeResetDraftButton")
	_click("WardrobeItemsTab")
	_stage("red_blindfold")
	_stage("silver_flow")
	_click("WardrobeSetsTab")
	_save_preset(2)
	for index in Wardrobe.PRESET_SLOTS:
		var current := game.progress.wardrobe_outfit()
		_click("WardrobePresetPreview_%d" % index)
		assert(panel.draft == preset_outfits[index] and game.progress.wardrobe_outfit() == current)
		_click("WardrobeApplyButton")
		assert(game.progress.wardrobe_outfit() == preset_outfits[index])
	_close_page()
	return true

func _save_preset(index: int) -> void:
	var outfit := _panel().draft.duplicate()
	_set_preset_name(index, " " + PRESET_NAMES[index] + " ")
	_click("WardrobePresetSave_%d" % index)
	assert(game.progress.wardrobe_presets[index] == {"name": PRESET_NAMES[index], "outfit": outfit})
	preset_outfits.append(outfit)

func _set_preset_name(index: int, caption: String) -> void:
	var field := _preset_field(index)
	field.text = caption
	field.text_changed.emit(field.text)

func _preset_field(index: int) -> LineEdit:
	return _panel().find_child("WardrobePresetName_%d" % index, true, false) as LineEdit

func _earn_drop(realm: String, id: String) -> void:
	assert(game.progress.count(id) == 0)
	_press(KEY_G)
	_click("RealmSelect_" + realm)
	_click("RealmWish_" + realm)
	_click("WishTarget_" + id)
	_click("RealmMode_%s_normal" % realm)
	for enemy in game.enemies.duplicate():
		game._hit(enemy, 9999)
	assert(is_instance_valid(game.oath_chest))
	game.realm_chest_seed = 7
	game._teleport(game.oath_chest.position + Vector3.UP * 0.23, 0.0)
	_press(KEY_F)
	assert(game.progress.count(id) == 1 and game.progress.wish_book.target(realm).is_empty())
	assert(not game.in_trial)

func _check_effects_and_mantle() -> bool:
	_open_wardrobe()
	_stage("frost_crown")
	_stage("star_bells")
	_click("WardrobeApplyButton")
	assert(game.wardrobe_view.effect_views.has("head") and game.wardrobe_view.effect_views.has("waist"))
	_click("WardrobeSlot_head")
	var crown := game.wardrobe_view.views.head
	_click("WardrobeEffect_frost_crown")
	assert("frost_crown" in game.progress.wardrobe_muted)
	assert(game.wardrobe_view.views.head == crown and not game.wardrobe_view.effect_views.has("head"))
	assert(game.wardrobe_view.effect_views.has("waist"))
	_close_page()
	_press(KEY_T)
	assert(_chimes().size() == 1 and _chimes()[0].stream is AudioStreamWAV)
	_clear_chimes()
	_open_wardrobe()
	_click("WardrobeSlot_waist")
	_click("WardrobeEffect_star_bells")
	assert("star_bells" in game.progress.wardrobe_muted and not game.wardrobe_view.effect_views.has("waist"))
	_close_page()
	_press(KEY_T)
	assert(_chimes().is_empty())
	_open_wardrobe()
	_click("WardrobeSlot_waist")
	_click("WardrobeEffect_star_bells")
	assert("star_bells" not in game.progress.wardrobe_muted)
	_clear_chimes()
	_click("WardrobeClearSlot")
	_click("WardrobeApplyButton")
	_close_page()
	_press(KEY_T)
	assert(_chimes().is_empty() and not game.progress.wardrobe_outfit().has("waist"))
	_open_wardrobe()
	_stage("star_bells")
	_click("WardrobeApplyButton")
	_click("WardrobeEffect_star_bells")
	_close_page()
	_press(KEY_B)
	_click("BagFilter_token")
	_click("BagItem_" + Data.FROST_TROPHY)
	_click("Mantle_" + Data.FROST_TROPHY)
	assert(game.progress.equipped_mantle == Data.FROST_TROPHY)
	assert(game.mantle_view == game.wardrobe_view.views.back and game.wardrobe_view.effect_views.has("back"))
	assert(game.wardrobe_view.views.head == crown and game.progress.wardrobe_outfit().waist == "star_bells")
	_close_page()
	return true

func _check_reload() -> bool:
	var outfit := game.progress.wardrobe_outfit()
	var finished_session := game
	finished_session.queue_free()
	await finished_session.tree_exited
	_open_session()
	assert(game.progress.wardrobe_outfit() == outfit and game.progress.equipped_mantle == Data.FROST_TROPHY)
	assert("frost_crown" in game.progress.wardrobe_muted and "star_bells" in game.progress.wardrobe_muted)
	assert(game.character.settings == base_profile.merged(StarterView.HAIR_PROFILES.silver_flow, true))
	assert(game.character_data == base_profile and game.mantle_view == game.wardrobe_view.views.back)
	assert(game.wardrobe_view.views.size() == 6 and game.wardrobe_view.effect_views.keys() == ["back"])
	for view in game.wardrobe_view.views.values():
		assert(is_instance_valid(view) and view.get_parent() == game.character.skeleton)
	assert(int(Profile.read_record(save_path).version) >= 15)
	_open_wardrobe()
	_click("WardrobeSetsTab")
	for index in Wardrobe.PRESET_SLOTS:
		assert(_preset_field(index).text == PRESET_NAMES[index])
		_click("WardrobePresetPreview_%d" % index)
		assert(_panel().draft == preset_outfits[index] and game.progress.wardrobe_outfit() == outfit)
	_close_page()
	return true

func _chimes() -> Array[AudioStreamPlayer]:
	var playing: Array[AudioStreamPlayer] = []
	for child in game.get_children():
		if child is AudioStreamPlayer and not child.is_queued_for_deletion():
			playing.append(child)
	return playing

func _clear_chimes() -> void:
	for player in _chimes():
		player.queue_free()

func _open_session() -> void:
	game = Session.new()
	game.profile_path = profile_path
	game.character_data = base_profile.duplicate()
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(game)

func _open_wardrobe() -> void:
	_press(KEY_Y)
	_panel()

func _panel() -> WardrobePanel:
	assert(game.journal.active_page == "wardrobe" and is_instance_valid(game.journal.wardrobe_panel))
	return game.journal.wardrobe_panel

func _stage(id: String) -> void:
	_click("WardrobeSlot_" + str(Wardrobe.ITEMS[id].slot))
	_click("WardrobeItem_" + id)

func _button(name: String) -> Button:
	return game.journal.page_content.find_child(name, true, false) as Button

func _click(name: String) -> void:
	var control := _button(name)
	assert(control != null and not control.disabled and control.is_visible_in_tree(), "Cannot click " + name)
	control.pressed.emit()

func _has_label(text: String) -> bool:
	for label: Label in game.journal.page_content.find_children("*", "Label", true, false):
		if text in label.text:
			return true
	return false

func _close_page() -> void:
	_press(KEY_ESCAPE)
	assert(game.journal.active_page.is_empty())

func _press(key: Key, typed := "") -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = true
	if not typed.is_empty():
		event.unicode = typed.unicode_at(0)
	root.push_input(event)
	event = event.duplicate()
	event.pressed = false
	root.push_input(event)
