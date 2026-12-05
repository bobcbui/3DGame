extends Node
## Local Cultivation preferences and their scoped runtime overrides.

signal changed

const DEFAULTS := {"volume": 100, "fullscreen": false, "render_scale": 100, "fps_limit": 60, "sensitivity": 100, "invert_y": false}
const SCALES := [70, 85, 100]
const FPS_LIMITS := [30, 60, 120]
const AUDIO_BUS: StringName = &"Cultivation"
const SECTION := "settings"

var settings_path := ""
var values: Dictionary = DEFAULTS.duplicate()

var _viewport: Viewport
var _previous_scale := 1.0
var _window: Window
var _previous_mode := Window.MODE_WINDOWED
var _previous_rect := Rect2i()
var _windowed_mode := Window.MODE_WINDOWED
var _windowed_rect := Rect2i()
var _display_changed := false
var _previous_fps := 0
var _previous_audio_db := 0.0
var _previous_audio_mute := false

func _ready() -> void:
	_window = get_window()
	_previous_mode = _window.mode
	_previous_rect = Rect2i(_window.position, _window.size)
	_previous_fps = Engine.max_fps
	_prepare_audio_bus()
	_load_options()
	if _previous_mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]:
		values.fullscreen = true
	_apply_audio()
	Engine.max_fps = int(values.fps_limit)
	apply_display()

func _exit_tree() -> void:
	Engine.max_fps = _previous_fps
	_restore_viewport()
	var index := AudioServer.get_bus_index(AUDIO_BUS)
	if index >= 0:
		AudioServer.set_bus_volume_db(index, _previous_audio_db)
		AudioServer.set_bus_mute(index, _previous_audio_mute)
	if _display_changed and can_change_display():
		_restore_window(_previous_mode, _previous_rect)

func set_option(id: String, value: Variant) -> bool:
	if not DEFAULTS.has(id):
		return false
	var next: Variant = cleaned(id, value)
	if values[id] == next:
		return false
	values[id] = next
	if is_inside_tree():
		match id:
			"volume":
				_apply_audio()
			"fullscreen":
				apply_display()
			"render_scale":
				apply_viewport(_viewport)
			"fps_limit":
				Engine.max_fps = int(next)
	_save_options()
	changed.emit()
	return true

func can_change_display() -> bool:
	return DisplayServer.get_name() != "headless" and not Engine.is_embedded_in_editor() \
		and is_instance_valid(_window) and not _window.is_embedded()

func apply_display() -> void:
	if not can_change_display():
		return
	var full := _window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
	if bool(values.fullscreen) == full:
		return
	if values.fullscreen:
		_windowed_mode = Window.MODE_MAXIMIZED if _window.mode == Window.MODE_MAXIMIZED else Window.MODE_WINDOWED
		if _window.mode == Window.MODE_WINDOWED:
			_windowed_rect = Rect2i(_window.position, _window.size)
		_window.mode = Window.MODE_FULLSCREEN
	else:
		_restore_window(_windowed_mode, _windowed_rect)
	_display_changed = true

func apply_viewport(viewport: Viewport) -> void:
	if not is_instance_valid(viewport) or not viewport is SubViewport:
		return
	if viewport != _viewport:
		_restore_viewport()
		_viewport = viewport
		_previous_scale = viewport.scaling_3d_scale
	if RenderingServer.get_current_rendering_method() == "gl_compatibility" \
			and viewport.scaling_3d_mode != Viewport.SCALING_3D_MODE_BILINEAR:
		viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	viewport.scaling_3d_scale = float(values.render_scale) / 100.0

func _restore_viewport() -> void:
	if is_instance_valid(_viewport):
		_viewport.scaling_3d_scale = _previous_scale

static func cleaned(id: String, value: Variant) -> Variant:
	match id:
		"volume":
			return clampi(value, 0, 100) if value is int else DEFAULTS.volume
		"sensitivity":
			return clampi(value, 25, 200) if value is int else DEFAULTS.sensitivity
		"fullscreen", "invert_y":
			return value if value is bool else DEFAULTS[id]
		"render_scale":
			return value if value is int and value in SCALES else DEFAULTS.render_scale
		"fps_limit":
			return value if value is int and value in FPS_LIMITS else DEFAULTS.fps_limit
	return null

func _prepare_audio_bus() -> void:
	var index := AudioServer.get_bus_index(AUDIO_BUS)
	if index < 0:
		AudioServer.add_bus()
		index = AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, AUDIO_BUS)
	_previous_audio_db = AudioServer.get_bus_volume_db(index)
	_previous_audio_mute = AudioServer.is_bus_mute(index)

func _apply_audio() -> void:
	var index := AudioServer.get_bus_index(AUDIO_BUS)
	if index < 0:
		return
	var amount := float(values.volume) / 100.0
	AudioServer.set_bus_mute(index, amount <= 0.0)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(amount, 0.0001)))

func _restore_window(mode: Window.Mode, rectangle: Rect2i) -> void:
	_window.mode = mode
	if mode == Window.MODE_WINDOWED and rectangle.has_area():
		_window.size = rectangle.size
		_window.position = rectangle.position

func _load_options() -> void:
	if settings_path.is_empty():
		return
	var file := ConfigFile.new()
	if file.load(settings_path) != OK:
		return
	for id: String in DEFAULTS:
		values[id] = cleaned(id, file.get_value(SECTION, id, DEFAULTS[id]))

func _save_options() -> void:
	if settings_path.is_empty():
		return
	var file := ConfigFile.new()
	for id: String in DEFAULTS:
		file.set_value(SECTION, id, values[id])
	var temporary := "%s.%d.tmp" % [settings_path, OS.get_process_id()]
	var result := file.save(temporary)
	if result == OK:
		result = DirAccess.rename_absolute(temporary, settings_path)
	if result != OK:
		if FileAccess.file_exists(temporary):
			DirAccess.remove_absolute(temporary)
		push_warning("萝莉修仙传设置未能保存（%s）" % error_string(result))
