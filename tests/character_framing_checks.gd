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
			await _check_jump("%d-jump-%d" % [rig, height])
			editor.side_buttons[Editor.Pane.HAIR].pressed.emit()
		# The side of the head can extend beyond the upper-body framing.
		# Inspect left and right turns of a base cut and two swept ponytails.
		for cut in [0, 3, 7, 19]:
			editor._set_bangs(cut)
			editor.framing_buttons[1].pressed.emit()
			for direction in [-112.5, -67.5, 90., 112.5]:
				editor._set_view(deg_to_rad(direction))
				await _inspect_sides("%d-%d-%s" % [rig, cut, direction])
		editor._frame_category()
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

func _check_jump(tag: String) -> void:
	var zoom := editor.target_zoom
	var standing_top := 0
	editor._select_fit_action(editor.TryOn.Pose.JUMP)
	for frame in 96:
		editor._process(1. / 60.)
		if frame not in [38, 45, 54, 61, 78, 89]: continue
		await process_frame
		await RenderingServer.frame_post_draw
		var image := editor.viewport.get_texture().get_image()
		var bounds := image.get_used_rect()
		var margin := mini(bounds.position.y, image.get_height() - bounds.end.y)
		if frame == 38: standing_top = bounds.position.y
		if frame == 61: assert(standing_top - bounds.position.y > image.get_height() * .20)
		# The shortest rig compresses to ~44% of this frame on landing.
		if margin < image.get_height() * .018 or bounds.size.y < image.get_height() * .41:
			print("Jump: ", tag, " @", frame, " silhouette=", bounds, " viewport=", image.get_size())
			failures += 1
		frames += 1
	editor._select_fit_action(editor.TryOn.Pose.IDLE)
	assert(is_equal_approx(zoom, editor.target_zoom))

func _inspect_sides(tag: String) -> void:
	editor.camera.position = Vector3(0., editor.target_focus, editor.target_zoom)
	editor.avatar.rotation.y = editor.target_rotation
	await process_frame
	await RenderingServer.frame_post_draw
	var frame := editor.viewport.get_texture().get_image()
	var area := Rect2i(0, 0, frame.get_width(), roundi(frame.get_height() * .57))
	var hair := frame.get_region(area).get_used_rect()
	var margin := mini(hair.position.x, area.size.x - hair.end.x)
	if margin < 2 or hair.size.x < area.size.x * .27:
		print("Sides: ", tag, " silhouette=", hair, " area=", area)
		failures += 1
	frames += 1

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
