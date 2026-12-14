extends Node

const CursorArt := preload("res://scripts/game_cursor_art.gd")

var _images: Array[Image] = []
var _hand_users := 0

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	for shape in range(Input.CURSOR_ARROW, Input.CURSOR_HELP + 1):
		_images.append(CursorArt.make_image(shape))
	_apply_art(false)

# Native controls can request their own cursor (text, drag, resize). Override
# their artwork too, and restore the normal set when the last owner exits.
func use_pointing_hand(active: bool) -> void:
	var before := _hand_users
	_hand_users = maxi(0, _hand_users + (1 if active else -1))
	if (before == 0) == (_hand_users == 0): return
	_apply_art(_hand_users > 0)

func _apply_art(hand: bool) -> void:
	if _images.is_empty(): return
	for shape in _images.size():
		var art := Input.CURSOR_POINTING_HAND if hand else shape
		Input.set_custom_mouse_cursor(_images[art], shape as Input.CursorShape, CursorArt.hotspot(art))
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if hand else Input.CURSOR_ARROW)
	get_viewport().update_mouse_cursor_state()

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
