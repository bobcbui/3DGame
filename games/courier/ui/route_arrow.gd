extends Control

const INK := Color("#20372f")
const PAPER := Color("#fff5de")
const PICKUP := Color("#f5b54a")
const DELIVERY := Color("#46c6a2")

var edge := 0
var metres := 0
var carrying := false
var typeface := SystemFont.new()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	typeface.font_names = PackedStringArray(["Bahnschrift", "Arial"])
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func point_to(camera: Camera3D, target: Vector3, distance: int, has_food: bool) -> void:
	var marker := target + Vector3.UP * 1.2
	var viewport_size := camera.get_viewport().get_visible_rect().size
	var next_edge := 0
	if camera.is_position_behind(marker):
		var local_x := camera.global_basis.x.dot(marker - camera.global_position)
		next_edge = -1 if local_x < 0.0 else 1
	else:
		var projected := camera.unproject_position(marker)
		if projected.x < viewport_size.x * 0.045:
			next_edge = -1
		elif projected.x > viewport_size.x * 0.955:
			next_edge = 1
	if edge != next_edge or metres != distance or carrying != has_food:
		edge = next_edge
		metres = distance
		carrying = has_food
		queue_redraw()

func _draw() -> void:
	if edge == 0:
		return
	var origin := Vector2(38 if edge < 0 else size.x - 38, size.y * 0.5)
	var accent := DELIVERY if carrying else PICKUP
	draw_circle(origin + Vector2(0, 2), 21.0, Color(0.08, 0.1, 0.09, 0.35), true, -1, true)
	draw_circle(origin, 20.0, INK, true, -1, true)
	draw_arc(origin, 17.5, 0.0, TAU, 48, accent, 1.6, true)
	var points := PackedVector2Array([
		origin + Vector2(-4 * edge, -7),
		origin + Vector2(5 * edge, 0),
		origin + Vector2(-4 * edge, 7)])
	draw_polyline(points, accent, 3.4, true)
	draw_rect(Rect2(origin + Vector2(-25, 23), Vector2(50, 20)), INK)
	draw_string(typeface, origin + Vector2(-25, 38), "%d m" % metres, HORIZONTAL_ALIGNMENT_CENTER, 50, 14, PAPER)
