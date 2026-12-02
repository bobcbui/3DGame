extends Node

const CursorArt := preload("res://scripts/game_cursor_art.gd")

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	for shape in range(Input.CURSOR_ARROW, Input.CURSOR_HELP + 1):
		Input.set_custom_mouse_cursor(CursorArt.make_image(shape), shape as Input.CursorShape, CursorArt.hotspot(shape))

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and is_inside_tree():
		get_viewport().update_mouse_cursor_state()

static func add_viewport_surface(viewport: SubViewport, shape: Control.CursorShape) -> Control:
	var surface := Control.new()
	surface.name = "ViewportCursorSurface"
	surface.mouse_filter = Control.MOUSE_FILTER_PASS
	viewport.add_child(surface)
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_viewport_shape(surface, shape)
	return surface

static func set_viewport_shape(surface: Control, shape: Control.CursorShape) -> void:
	if not is_instance_valid(surface):
		return
	surface.mouse_default_cursor_shape = shape
	var viewport := surface.get_parent() as SubViewport
	if viewport == null:
		return
	var container := viewport.get_parent() as SubViewportContainer
	if container == null or container.mouse_default_cursor_shape == shape:
		return
	container.mouse_default_cursor_shape = shape
	# Refresh a stationary pointer while the outer viewport reports this container as hovered.
	if container.is_inside_tree() and container.get_viewport().gui_get_hovered_control() == container:
		DisplayServer.cursor_set_shape(shape as DisplayServer.CursorShape)

static func aim_reticle() -> TextureRect:
	var reticle := TextureRect.new()
	reticle.name = "GameAimReticle"
	reticle.texture = ImageTexture.create_from_image(CursorArt.make_image(Input.CURSOR_CROSS))
	reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return reticle
