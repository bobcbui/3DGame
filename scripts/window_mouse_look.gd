extends RefCounted
## RDP can deliver only an absolute cursor, which stops moving at the client screen edge.

const NATIVE_CLASS := &"MorphClothKernel"
const REMOTE_METHOD := &"windows_remote_session"
const EDGE_WIDTH_PX := 6
const EDGE_SPEED_PX_PER_SECOND := 900.0

var _poll_on_windows := false
var _remote := false
var _locked := false
var _window_rect := Rect2i()
var _visible_rect := Rect2i()
var _last_position := Vector2i.ZERO
var _edge_direction := Vector2i.ZERO

func _init(poll_on_windows := false) -> void:
	var windows := OS.has_feature("windows") and DisplayServer.get_name() != "headless"
	_poll_on_windows = windows and poll_on_windows
	_remote = windows and _is_remote_windows()

func _is_remote_windows() -> bool:
	if ClassDB.class_exists(NATIVE_CLASS) and ClassDB.class_has_method(NATIVE_CLASS, REMOTE_METHOD):
		return int(ClassDB.class_call_static(NATIVE_CLASS, REMOTE_METHOD)) != 0
	return OS.get_environment("SESSIONNAME").to_upper().begins_with("RDP-")

func lock_mode() -> Input.MouseMode:
	return Input.MOUSE_MODE_CONFINED_HIDDEN if _remote or _poll_on_windows else Input.MOUSE_MODE_CAPTURED

func set_released(released: bool) -> void:
	_locked = not released
	_window_rect = Rect2i()
	_edge_direction = Vector2i.ZERO
	# A running game can move between the console and an RDP session.
	if _locked and OS.has_feature("windows") and DisplayServer.get_name() != "headless":
		_remote = _is_remote_windows()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if released else lock_mode()

func motion_from_event(event: InputEventMouseMotion) -> Vector2:
	if _poll_on_windows:
		return Vector2.ZERO
	if _remote:
		# A position sample accounts for OS events. Allow relative-only scripted input.
		if _locked and event.screen_relative.is_zero_approx():
			return event.relative
		return Vector2.ZERO
	return event.screen_relative if not event.screen_relative.is_zero_approx() else event.relative

func sample_window_motion(window: Window, delta: float) -> Vector2:
	if not _locked or not (_remote or _poll_on_windows):
		return Vector2.ZERO
	if not window.has_focus() or Input.mouse_mode != lock_mode():
		_window_rect = Rect2i()
		return Vector2.ZERO
	var id := window.get_window_id()
	var bounds := Rect2i(DisplayServer.window_get_position(id), DisplayServer.window_get_size(id))
	if not bounds.has_area():
		_window_rect = Rect2i()
		return Vector2.ZERO
	var position := DisplayServer.mouse_get_position()
	if bounds != _window_rect:
		_window_rect = bounds
		_visible_rect = _visible_window_bounds(bounds)
		_last_position = position
		_edge_direction = Vector2i.ZERO
		return Vector2.ZERO
	if _remote:
		return _remote_motion(position, delta)
	# The courier controller also polls on the local Windows desktop, where warping works.
	var motion := Vector2(position - _last_position)
	_last_position = position
	var margin := mini(72, mini(bounds.size.x, bounds.size.y) / 8)
	if not bounds.grow(-margin).has_point(position):
		DisplayServer.warp_mouse(bounds.size / 2)
		_last_position = DisplayServer.mouse_get_position()
	return motion

static func _visible_window_bounds(bounds: Rect2i) -> Rect2i:
	var visible := Rect2i()
	for screen in DisplayServer.get_screen_count():
		var monitor := Rect2i(DisplayServer.screen_get_position(screen), DisplayServer.screen_get_size(screen))
		var part := bounds.intersection(monitor)
		if part.has_area():
			visible = visible.merge(part) if visible.has_area() else part
	return visible if visible.has_area() else bounds

func _remote_motion(position: Vector2i, delta: float) -> Vector2:
	var movement := position - _last_position
	_last_position = position
	var motion := Vector2(movement)
	for axis in 2:
		var edge := 0
		if position[axis] < _visible_rect.position[axis] + EDGE_WIDTH_PX:
			edge = -1
		elif position[axis] >= _visible_rect.end[axis] - EDGE_WIDTH_PX:
			edge = 1
		if movement[axis] != 0:
			# Only outward movement arms the edge. A single inward pixel releases it.
			_edge_direction[axis] = edge if signi(movement[axis]) == edge else 0
		elif edge != 0 and _edge_direction[axis] == edge:
			motion[axis] = edge * EDGE_SPEED_PX_PER_SECOND * clampf(delta, 0.0, 0.1)
	return motion
