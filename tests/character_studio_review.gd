extends SceneTree
## Capture the real lobby with the same character, camera and UI on each run.
## Pass a new directory after -- or use the isolated test runner's user://.

const Hub := preload("res://game.tscn")
const Editor := preload("res://scripts/lobby_character_editor.gd")
const Profile := preload("res://scripts/character_profile.gd")

var editor: Editor
var output: String
var shots := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	assert(DisplayServer.get_name() != "headless")
	var args := OS.get_cmdline_user_args()
	output = args[0] if not args.is_empty() else "user://studio-%d" % OS.get_process_id()
	assert(DirAccess.make_dir_recursive_absolute(output) == OK)
	var profile := "user://studio-review-%d.json" % OS.get_process_id()
	assert(Profile.write(Profile.defaults(), profile) == OK)
	var hub = Hub.instantiate()
	hub.profile_path = profile
	root.add_child(hub)
	var tabs := hub.screen.find_child("LobbyTabs", true, false) as TabBar
	tabs.current_tab = hub.LobbyTab.FACE
	editor = hub._room_editor
	# Step the real studio controller manually so the images don't depend on
	# window focus or on how quickly a particular GPU renders each frame.
	editor.set_process(false)
	for gender: String in Profile.GENDERS:
		editor.gender_buttons[gender].pressed.emit()
		editor.avatar._next_blink = 60.0
		editor._select_category(Editor.Pane.FACE)
		editor.angle_buttons[0].pressed.emit()
		await _capture(gender + "-face")
		var prior := editor.data.duplicate(true)
		editor.angle_buttons[3].pressed.emit()
		for mode in [0, 2, 1]:
			editor.framing_buttons[mode].pressed.emit()
			assert(editor.view_mode == mode and editor.framing_buttons[mode].get_meta("active"))
		await _capture(gender + "-oblique")
		assert(editor.angle_buttons[3].get_meta("active") and editor.data == prior)
		assert(absf(angle_difference(editor.avatar.rotation.y, -PI / 4.)) < .01)
		assert(editor.compare_button.get_parent().get_combined_minimum_size().x <= editor.size.x + 1.)
		assert(editor.compare_button.get_global_rect().end.x <= editor.get_global_rect().end.x + 1.)
		editor.angle_buttons[0].pressed.emit()
		editor.side_buttons[Editor.Pane.FEATURES].pressed.emit()
		await _capture(gender + "-features")
		editor.side_buttons[Editor.Pane.HAIR].pressed.emit()
		await _capture(gender + "-hair")
		editor.side_buttons[Editor.Pane.BODY].pressed.emit()
		editor.angle_buttons[0].pressed.emit()
		await _capture(gender + "-body")
		editor.pose_menu.get_popup().id_pressed.emit(1)
		await _capture(gender + "-gesture")
		editor.pose_menu.get_popup().id_pressed.emit(0)
	tabs.current_tab = hub.LobbyTab.GAMES
	assert(not editor.visible and editor.fit_action == 0)
	hub.queue_free()
	await process_frame
	DirAccess.remove_absolute(profile)
	print("CHARACTER_STUDIO_REVIEW_OK shots=", shots)
	quit()


func _capture(tag: String) -> void:
	for i in 54:
		editor._process(1.0 / 60.0)
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	assert(not image.is_empty())
	var filename := output.path_join(tag + ".png")
	assert(not FileAccess.file_exists(filename), filename)
	assert(image.save_png(filename) == OK)
	print(tag, " screen=", image.get_size(), " stage=", editor.viewport.size, " panel=", editor.size,
			" options=", editor.parameter_scroll.size)
	shots += 1
