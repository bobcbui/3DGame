extends SceneTree
## Headless checks replay absolute samples. A windowed run also checks the Windows cursor through to camera yaw.
const Session := preload("res://games/cultivation/cultivation_session.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Look := preload("res://scripts/window_mouse_look.gd")
class RemoteLook extends Look:
	func _is_remote_windows() -> bool:
		return true

var game
var lakeside := false
var start_cursor: Vector2i

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	if not _check_absolute_samples():
		printerr("WINDOWS_RDP_CAMERA_FAILED: absolute cursor replay")
		quit(1)
		return
	print("RDP_ABSOLUTE_REPLAY_OK")
	var simulate := "--simulate-rdp" in OS.get_cmdline_user_args()
	if DisplayServer.get_name() == "headless" or not OS.has_feature("windows") or not (simulate or Look.new()._is_remote_windows()):
		print("SKIP: Windows RDP display required, or use -- --simulate-rdp on the console")
		quit()
		return
	start_cursor = DisplayServer.mouse_get_position()
	lakeside = "--lakeside" in OS.get_cmdline_user_args()
	game = preload("res://games/princess/princess_session.gd").new() if lakeside else Session.new()
	if simulate:
		game._mouse_look = RemoteLook.new()
	print("Windows RDP camera test, simulated session detection: ", simulate)
	game.profile_path = ""
	game.character_data = Profile.defaults()
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(game)
	if not game.initial_content_built: await game.initial_content_ready
	# Exercise edge hold at the timber office with its eave beside the camera.
	if lakeside:
		game._walk_to(game.estate.ground(Vector2(1,11))+Vector3.UP*.08)
		game._update_location()
	else:
		game._ground_teleport(game.Way.LEDGER+Vector2(0,-2.1),0)
	root.grab_focus()
	for i in 12: await process_frame
	if not root.has_focus() or Input.mouse_mode != Input.MOUSE_MODE_CONFINED_HIDDEN:
		_finish("the game did not acquire the RDP cursor")
		return
	game.set_process(false)
	game.set_physics_process(false)
	var size := DisplayServer.window_get_size(root.get_window_id())
	var center := size / 2
	for direction: int in [1, -1]:
		var edge := Vector2i(size.x - 2 if direction > 0 else 1, center.y)
		_place_cursor(center)
		game.pitch = 0.2
		_place_cursor(edge)
		game._update_camera(1.0)
		var turn := 0.0
		var camera_turn := 0.0
		var previous: float = game.yaw
		var camera_previous: float = game.camera.rotation.y
		# Advance five seconds without sending any further mouse packets.
		for frame in 300:
			_tick()
			turn += angle_difference(previous, game.yaw)
			previous = game.yaw
			camera_turn += angle_difference(camera_previous, game.camera.rotation.y)
			camera_previous = game.camera.rotation.y
		print("edge ", direction, " input degrees ", rad_to_deg(turn), " camera degrees ", rad_to_deg(camera_turn))
		if -direction * turn < 2.0 * TAU or -direction * camera_turn < 2.0 * TAU:
			_finish("camera stalled or turned the wrong way at the window edge")
			return
		if absf(game.pitch - 0.2) > 0.005:
			_finish("horizontal turning changed the pitch")
			return
		_place_cursor(edge - Vector2i(direction * 3, 0))
		var stopped: float = game.yaw
		for i in 15: _tick()
		if absf(angle_difference(stopped, game.yaw)) > 0.002:
			_finish("camera continued after an inward mouse movement")
			return
	_place_cursor(Vector2i(center.x, size.y - 1))
	for i in 100: _tick()
	var tilted: float = game.pitch
	for i in 20:
		_tick()
		if not is_equal_approx(game.pitch, tilted):
			_finish("vertical edge hold oscillated")
			return
	_place_cursor(Vector2i(center.x, size.y - 9))
	if tilted < 1.0 or game.pitch >= tilted:
		_finish("camera could not tilt back from the limit")
		return
	if lakeside: game._show("map")
	else: game.journal.open_page("map")
	var released_yaw: float = game.yaw
	_place_cursor(Vector2i(1, center.y))
	if lakeside: game._show("")
	else: game.journal.close_page()
	for i in 12: _tick()
	if absf(angle_difference(released_yaw, game.yaw)) > 0.002:
		_finish("stale edge motion after closing map")
		return
	var alt := InputEventKey.new()
	alt.keycode = KEY_ALT
	alt.physical_keycode = KEY_ALT
	alt.pressed = true
	alt.alt_pressed = true
	game._input(alt)
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		_finish("Alt did not release the cursor")
		return
	_place_cursor(center)
	alt.pressed = false
	alt.alt_pressed = false
	game._input(alt)
	for i in 8: _tick()
	if Input.mouse_mode != Input.MOUSE_MODE_CONFINED_HIDDEN or absf(angle_difference(released_yaw, game.yaw)) > 0.002:
		_finish("camera jumped on releasing Alt")
		return
	_finish("")

func _check_absolute_samples() -> bool:
	for fps: int in [30, 60, 144]:
		var look := Look.new()
		look._visible_rect = Rect2i(-1650, -120, 1440, 900)
		var center := look._visible_rect.get_center()
		var edge := Vector2i(look._visible_rect.end.x - 1, center.y)
		var delta := 1.0 / fps
		look._last_position = center
		if look._remote_motion(edge, delta) != Vector2(edge - center):
			return false
		var held := Vector2.ZERO
		for frame in fps * 5:
			held += look._remote_motion(edge, delta)
		if not held.is_equal_approx(Vector2(5 * Look.EDGE_SPEED_PX_PER_SECOND, 0)):
			return false
		var inward := edge - Vector2i(1, 0)
		if look._remote_motion(inward, delta) != Vector2.LEFT or look._remote_motion(inward, delta) != Vector2.ZERO:
			return false
	return true

func _place_cursor(point: Vector2i) -> void:
	DisplayServer.warp_mouse(point)
	_tick()

func _tick() -> void:
	game._process(1.0 / 60.0)
	game._update_camera(1.0 / 60.0)

func _finish(problem: String) -> void:
	game.queue_free()
	await game.tree_exited
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	DisplayServer.warp_mouse(start_cursor - DisplayServer.window_get_position(root.get_window_id()))
	if problem.is_empty():
		print("WINDOWS_RDP_CAMERA_OK")
	else:
		printerr("WINDOWS_RDP_CAMERA_FAILED: ", problem)
	quit(int(not problem.is_empty()))
