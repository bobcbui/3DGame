extends RefCounted
## Remote Windows sessions may report ordinary window motion without raw input.

const NATIVE_CLASS := &"MorphClothKernel"
const REMOTE_METHOD := &"windows_remote_session"
const WINDOW_EVENT_HOLDOFF_MS := 100
const RECENTER_SETTLE_MS := 200
const RECENTER_TOLERANCE_PX := 3.0
static var _remote_windows: Variant

var _uses_window_position := false
var _poll_only := false
var _locked := false
var _window_rect := Rect2i()
var _window_interior := Rect2i()
var _viewport_to_window := Transform2D.IDENTITY
var _poll_position := Vector2.ZERO
var _event_position := Vector2.ZERO
var _last_window_event := -WINDOW_EVENT_HOLDOFF_MS
var _recenter_target := Vector2.ZERO
var _recenter_until := 0

func _init(poll_on_windows := false) -> void:
	_poll_only = poll_on_windows
	var native_windows := DisplayServer.get_name() != "headless" and OS.has_feature("windows")
	_uses_window_position = native_windows and (poll_on_windows or _is_remote_windows())

static func _is_remote_windows() -> bool:
	if _remote_windows == null:
		if ClassDB.class_exists(NATIVE_CLASS) and ClassDB.class_has_method(NATIVE_CLASS, REMOTE_METHOD):
			_remote_windows = int(ClassDB.class_call_static(NATIVE_CLASS, REMOTE_METHOD)) != 0
		else:
			_remote_windows = OS.get_environment("SESSIONNAME").begins_with("RDP-")
	return bool(_remote_windows)

func lock_mode() -> Input.MouseMode:
	return Input.MOUSE_MODE_CONFINED_HIDDEN if _uses_window_position else Input.MOUSE_MODE_CAPTURED

func set_released(released: bool) -> void:
	_locked = not released
	_window_rect = Rect2i()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if released else lock_mode()

func motion_from_event(event: InputEventMouseMotion) -> Vector2:
	var motion: Vector2 = event.screen_relative if not event.screen_relative.is_zero_approx() else event.relative
	if not _uses_window_position:
		return motion
	if not _locked or _poll_only or motion.is_zero_approx():
		return Vector2.ZERO
	# Scripted input can supply only a relative movement without a window position.
	if event.screen_relative.is_zero_approx():
		return motion
	if not _window_rect.has_area():
		return Vector2.ZERO
	var position := Vector2(_window_rect.position) + _viewport_to_window * event.position
	var now := Time.get_ticks_msec()
	_last_window_event = now
	if _is_recenter_sample(position, now):
		return Vector2.ZERO
	if _event_position == _recenter_target and not _window_interior.has_point(Vector2i(position)):
		return Vector2.ZERO
	# Godot's screen_relative can still include a discarded sample from the warp.
	motion = position - _event_position
	_event_position = position
	return motion

func sample_window_motion(window: Window) -> Vector2:
	if not _uses_window_position or not _locked:
		return Vector2.ZERO
	if not window.has_focus() or Input.mouse_mode != lock_mode():
		_window_rect = Rect2i()
		return Vector2.ZERO
	var window_id := window.get_window_id()
	var bounds := Rect2i(DisplayServer.window_get_position(window_id), DisplayServer.window_get_size(window_id))
	if bounds.size.x <= 0 or bounds.size.y <= 0:
		return Vector2.ZERO
	if bounds != _window_rect:
		_window_rect = bounds
		var margin := mini(72, floori(mini(bounds.size.x, bounds.size.y) * 0.125))
		_window_interior = bounds.grow(-margin)
		_last_window_event = -WINDOW_EVENT_HOLDOFF_MS
		_recenter(window, bounds.size)
		return Vector2.ZERO
	var now := Time.get_ticks_msec()
	var position := Vector2(DisplayServer.mouse_get_position())
	if _is_recenter_sample(position, now):
		return Vector2.ZERO
	var using_events := now - _last_window_event < WINDOW_EVENT_HOLDOFF_MS
	var at_edge := not _window_interior.has_point(Vector2i(position))
	var motion := Vector2.ZERO
	# When the remote cursor stays at the edge, retry the warp without turning again.
	if not using_events and not (at_edge and _poll_position == _recenter_target):
		motion = position - _poll_position
		if not motion.is_zero_approx():
			_event_position = position
	_poll_position = position
	if at_edge:
		_recenter(window, bounds.size)
	return motion

func _is_recenter_sample(position: Vector2, now: int) -> bool:
	if now >= _recenter_until:
		return false
	# Remote sessions can deliver old edge samples before the center notification.
	return not _window_interior.has_point(Vector2i(position)) \
		or position.distance_squared_to(_recenter_target) <= RECENTER_TOLERANCE_PX * RECENTER_TOLERANCE_PX

func _recenter(window: Window, size: Vector2i) -> void:
	var center := size / 2
	_viewport_to_window = window.get_final_transform()
	_recenter_target = Vector2(_window_rect.position + center)
	_poll_position = _recenter_target
	_event_position = _recenter_target
	_recenter_until = Time.get_ticks_msec() + RECENTER_SETTLE_MS
	DisplayServer.warp_mouse(center)
