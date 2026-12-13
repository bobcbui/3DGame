extends SceneTree
## Verify final rendered silhouettes, including alpha-cut cards and hair accessories.
const Hub := preload("res://game.tscn")
const Editor := preload("res://scripts/lobby_character_editor.gd")
const Profile := preload("res://scripts/character_profile.gd")

var editor: Editor
var closest_top := 1.0
var closest_bottom := 1.0
var failures := 0
var frames := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	assert(DisplayServer.get_name() != "headless")
	var path := "user://framing-%d.json" % OS.get_process_id()
	assert(Profile.write(Profile.defaults(), path) == OK)
	var hub = Hub.instantiate()
	hub.profile_path = path
	root.add_child(hub)
	var tabs := hub.screen.find_child("LobbyTabs", true, false) as TabBar
	tabs.current_tab = hub.LobbyTab.FACE
	editor = hub._room_editor
	editor.set_process(false)
	editor.side_buttons[Editor.Pane.HAIR].pressed.emit()
	for rig in 3:
		var base := Profile.defaults("male" if rig == 2 else "female")
		base.outfit_base = mini(rig, 1)
		var cuts := Profile.hair_styles(base.gender)
		for cut in cuts.size():
			var state := base.merged(Profile.hair_choice(base.gender, cut), true)
			editor._apply_state(state)
			await _inspect("%d-%s" % [rig, cuts[cut]], false)
		for height in [0.0, 100.0]:
			var tall := base.merged(Profile.hair_choice(base.gender, 11), true)
			tall.body_height = height
			editor._apply_state(tall)
			await _inspect("%d-updo-%d" % [rig, height], false)
			editor.side_buttons[Editor.Pane.BODY].pressed.emit()
			editor.angle_buttons[0].pressed.emit()
			await _inspect("%d-full-%d" % [rig, height], true)
			editor.side_buttons[Editor.Pane.HAIR].pressed.emit()
		var angle := editor.target_rotation
		tabs.current_tab = hub.LobbyTab.GAMES
		tabs.current_tab = hub.LobbyTab.FACE
		editor.set_process(false)
		if not is_equal_approx(angle, editor.target_rotation):
			print("Inconsistent hair orientation after reopening: ", rig)
			failures += 1
	var scroll := InputEventMouseButton.new()
	scroll.button_index = MOUSE_BUTTON_WHEEL_UP
	scroll.pressed = true
	var distance := editor.target_zoom
	editor._preview_input(scroll)
	editor._set_bangs(8)
	assert(is_equal_approx(editor.target_zoom, distance - .3))
	editor.compare_button.button_down.emit()
	editor.compare_button.button_up.emit()
	assert(is_equal_approx(editor.target_zoom, distance - .3))
	hub.queue_free()
	await process_frame
	DirAccess.remove_absolute(path)
	print("frames=", frames, " min_top=", closest_top, " min_bottom=", closest_bottom, " failures=", failures)
	if not failures: print("CHARACTER_FRAMING_OK")
	quit(int(failures > 0))

func _inspect(tag: String, full: bool) -> void:
	for i in 54:
		editor._process(1.0 / 60.0)
	await process_frame
	await RenderingServer.frame_post_draw
	var frame := editor.viewport.get_texture().get_image()
	var silhouette := frame.get_used_rect()
	var top := float(silhouette.position.y) / frame.get_height()
	var bottom := 1.0 - float(silhouette.end.y) / frame.get_height()
	closest_top = minf(top, closest_top)
	if full: closest_bottom = minf(bottom, closest_bottom)
	if top < .035 or top > .28 or silhouette.size.y < frame.get_height() * .60 or (full and bottom < .03):
		print("Framing: ", tag, " silhouette=", silhouette, " viewport=", frame.get_size())
		failures += 1
	frames += 1
