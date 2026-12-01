extends Control

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _draw() -> void:
	var center := Vector2(size.x * 0.5, size.y * 0.52)
	# A faint celestial compass around the 3D character.
	for x in range(0, int(size.x), 32):
		for y in range(75, int(size.y) - 35, 32):
			draw_circle(Vector2(x, y), 0.6, Color(0.65, 0.75, 0.84, 0.12))
	draw_arc(center, size.x * 0.40, -PI * 0.94, -PI * 0.06, 96, Color(0.65, 0.75, 0.84, 0.2), 1.0, true)
	draw_arc(center, size.x * 0.40, PI * 0.06, PI * 0.94, 96, Color(0.65, 0.75, 0.84, 0.2), 1.0, true)
	var radius := size.x * 0.40
	for i in 5:
		var a := -PI * 0.83 + i * PI * 0.415
		var p := center + Vector2(cos(a), sin(a)) * radius
		draw_line(p - Vector2(4, 0), p + Vector2(4, 0), Color(0.85, 0.75, 0.54, 0.55), 1.0, true)
		draw_line(p - Vector2(0, 4), p + Vector2(0, 4), Color(0.85, 0.75, 0.54, 0.55), 1.0, true)
