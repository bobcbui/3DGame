extends SceneTree

const Hub := preload("res://game.tscn")
const Profile := preload("res://scripts/character_profile.gd")
const Editor := preload("res://scripts/lobby_character_editor.gd")
var path := "user://lobby_quit_%d.json" % OS.get_process_id()
var expected_name := "退出测试"
var requested_exit := false

func _initialize() -> void:
	create_timer(15.0).timeout.connect(func():
		push_error("The settings exit button did not terminate the game")
		quit(1))
	call_deferred("_check")

func _check() -> void:
	var hub := Hub.instantiate()
	hub.profile_path = path
	root.add_child(hub)
	hub.screen.find_child("DisplaySettings", true, false).pressed.emit()
	var welcome_dialog := hub.screen.find_child("LobbySettings", true, false) as AcceptDialog
	assert(welcome_dialog.find_child("LobbyQuitGame", true, false) != null)
	welcome_dialog.get_ok_button().pressed.emit()
	await process_frame
	assert(not FileAccess.file_exists(path))
	var field := hub.screen.find_child("Nickname", true, false) as LineEdit
	field.text = expected_name
	field.text_submitted.emit(field.text)
	var editor := hub.screen.find_child("RoomEditor", true, false) as Editor
	assert(hub.screen.name == "Lobby" and editor.face_tools.visible)
	assert(Profile.read(path).name == expected_name)
	var settings := hub.screen.find_child("DisplaySettings", true, false) as Button
	editor.name_field.text = ""
	editor.name_field.text_changed.emit("")
	settings.pressed.emit()
	await process_frame
	var dialog := hub.screen.find_child("LobbySettings", true, false) as AcceptDialog
	var exit_button := dialog.find_child("LobbyQuitGame", true, false) as Button
	_click(dialog, exit_button)
	await process_frame
	assert(exit_button.text == "放弃修改并退出" and dialog.visible)
	if "--discard" in OS.get_cmdline_user_args():
		requested_exit = true
		_click(dialog, exit_button)
		return
	dialog.get_ok_button().pressed.emit()
	await process_frame
	expected_name = "已保存旅人"
	editor.name_field.text = expected_name
	editor.name_field.text_changed.emit(expected_name)
	settings.pressed.emit()
	await process_frame
	dialog = hub.screen.find_child("LobbySettings", true, false) as AcceptDialog
	exit_button = dialog.find_child("LobbyQuitGame", true, false)
	assert(exit_button.text == "退出游戏")
	requested_exit = true
	_click(dialog, exit_button)

func _click(window: Window, button: Button) -> void:
	var point := Vector2(window.position) + button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion, true)
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		event.pressed = down
		event.position = point
		event.global_position = point
		root.push_input(event, true)

func _finalize() -> void:
	var saved := Profile.read(path)
	if requested_exit and saved.get("name") == expected_name:
		print("MORPH_LOBBY_QUIT_OK ", expected_name)
	else:
		push_error("Lobby did not exit with the expected saved character")
	DirAccess.remove_absolute(path)
