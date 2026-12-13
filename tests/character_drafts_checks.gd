extends SceneTree
## Run the real lobby tab transition with only the shared preview and editor.

class EditorHub extends "res://scripts/game_hub.gd":
	func _ready() -> void:
		pass

const Profile := preload("res://scripts/character_profile.gd")
const Editor := preload("res://scripts/lobby_character_editor.gd")

func _initialize() -> void:
	_check.call_deferred()

func _check() -> void:
	var path := "user://character_drafts_%d.json" % OS.get_process_id()
	var female := Profile.defaults()
	female.name = "初晴"
	female.merge(Profile.hair_choice("female", 3), true)
	var male := Profile.defaults("male")
	male.name = "远航"
	male.merge(Profile.hair_choice("male", 8), true)
	assert(Profile.write(female, path, {"male":male}) == OK)
	var hub := EditorHub.new()
	hub.profile_path = path
	hub.profile = Profile.read(path)
	root.add_child(hub)
	var viewport := SubViewport.new()
	viewport.size = Vector2i(320, 240)
	hub.add_child(viewport)
	var preview := EditorHub.Preview.new()
	viewport.add_child(preview)
	preview.setup(2.09, 7.3, false, true)
	hub.lobby_avatar = preview.avatar
	var nickname := Label.new()
	hub.add_child(nickname)
	var pages := Control.new()
	hub.add_child(pages)
	var catalog := VBoxContainer.new()
	pages.add_child(catalog)
	var tabs := TabBar.new()
	hub.add_child(tabs)
	for title in ["游戏", "背包", "装扮", "捏脸"]:
		tabs.add_tab(title)
	tabs.tab_changed.connect(hub._change_lobby_tab.bind(tabs, pages, catalog, preview, nickname, func(_editing: bool): pass))
	tabs.current_tab = EditorHub.LobbyTab.FACE
	await process_frame
	var editor := hub._room_editor
	assert(not editor.has_unsaved_changes() and editor.reference_face == female)
	editor.gender_buttons.male.pressed.emit()
	assert(editor.data == male and editor.reference_face == male and editor.has_unsaved_changes())
	editor._undo()
	assert(editor.data == female and not editor.has_unsaved_changes())
	editor._redo()
	editor._set_bangs(18)
	_check_face_edits(editor)
	var selected := editor.data.duplicate(true)
	editor.compare_button.button_down.emit()
	assert(editor.avatar.settings == male)
	editor.compare_button.button_up.emit()
	assert(editor.avatar.settings == selected)
	editor.gender_buttons.female.pressed.emit()
	assert(editor.data == hub.profile and editor.has_unsaved_changes())
	tabs.current_tab = EditorHub.LobbyTab.GAMES
	assert(not editor.visible and not editor.has_unsaved_changes())
	assert(Profile.read(path) == female and Profile.appearances(path).male == selected)

	tabs.current_tab = EditorHub.LobbyTab.FACE
	editor._set_gender("male")
	assert(editor.reference_face == selected)
	editor.name_field.text = "  "
	editor.name_field.text_changed.emit("  ")
	editor._set_gender("female")
	var before := FileAccess.get_file_as_bytes(path)
	tabs.current_tab = EditorHub.LobbyTab.GAMES
	assert(editor.visible and tabs.current_tab == EditorHub.LobbyTab.FACE)
	assert("男性" in editor.toast_label.text and editor.has_unsaved_changes())
	assert(FileAccess.get_file_as_bytes(path) == before)
	editor._set_gender("male")
	assert(editor.data.name == "  " and editor.data.hair_style == 18)
	editor.name_field.text = " 新远航 "
	editor.name_field.text_changed.emit(" 新远航 ")
	editor._set_gender("female")
	tabs.current_tab = EditorHub.LobbyTab.GAMES
	selected.name = "新远航"
	assert(Profile.appearances(path).male == selected and Profile.read(path) == female)
	assert(editor.appearance_drafts.male == selected and not editor.has_unsaved_changes())
	hub.free()
	await process_frame
	DirAccess.remove_absolute(path)
	print("CHARACTER_DRAFTS_OK")
	quit()

func _check_face_edits(editor: Editor) -> void:
	editor._set_face_style(1)
	editor._select_category(Editor.Pane.FEATURES)
	for group in Profile.FEATURE_GROUPS.size():
		var item := editor.parameters.find_child("Feature%d_2" % group, true, false) as Button
		item.pressed.emit()
	editor._select_category(Editor.Pane.FACE)
	var mixed := editor.data.duplicate(true)
	editor.rng.seed = 8642
	editor._randomize_character()
	editor._undo()
	var depth := editor.undo_stack.size()
	var card := editor.parameters.find_child("FaceChoice1", true, false) as Button
	card.pressed.emit()
	assert(editor.data == mixed and not editor.redo_button.disabled and editor.undo_stack.size() == depth)
	var outline := editor.find_child("OutlineOnly", true, false) as Button
	var whole := editor.find_child("WholeFace", true, false) as Button
	assert(outline.get_meta("active") and not whole.get_meta("active"))
	editor._set_face_style(3)
	assert(editor._matches(Profile.face_choice("male", 3), Profile.SHAPE_KEYS))
	assert(editor._matches(mixed, Profile.FEATURE_KEYS))
	editor._undo()
	assert(editor.data == mixed)
	whole.pressed.emit()
	assert(editor.undo_stack.size() == depth and whole.get_meta("active"))
	editor._set_face_style(3)
	assert(editor._matches(Profile.face_choice("male", 3)) and editor.data.blush == mixed.blush)
	editor._undo()
	assert(editor.data == mixed)
	outline.pressed.emit()
	for gender in Profile.GENDERS:
		var plain := Profile.feature_choice(gender, 3, 1)
		var neutral := Profile.feature_choice(gender, 3, 0)
		assert(plain.lip_tint < neutral.lip_tint and plain.blush < neutral.blush)
	editor._reset_category()
	assert(editor._matches(Profile.defaults("male"), Profile.SHAPE_KEYS))
	assert(editor._matches(mixed, Profile.FEATURE_KEYS))
	editor._undo()
	assert(editor.data == mixed)
