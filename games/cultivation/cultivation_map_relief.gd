extends RefCounted
## Terrain symbols retain their screen size on both the atlas and compass map.

const TRAIL := Color("c8e4b5")
const FLOW := Color("96ece5")
const INK := Color("284740")

static func suspension(canvas: Control, a: Vector2, b: Vector2, clip: Rect2, color: Color) -> void:
	var cross := a.direction_to(b).orthogonal()
	for t: float in [.04,.13,.87,.96]:
		var anchor := a.lerp(b,t)
		if clip.grow(-5).has_point(anchor):
			canvas.draw_line(anchor-cross*3.5,anchor+cross*3.5,INK,2.8,true)
			canvas.draw_line(anchor-cross*3.5,anchor+cross*3.5,color,1.3,true)

static func waterfall(canvas: Control, upper: Vector2, lower: Vector2, clip: Rect2) -> void:
	var at := upper.lerp(lower,.48)
	if not clip.grow(-9).has_point(at):
		return
	var flow := upper.direction_to(lower)
	var side := flow.orthogonal()
	for offset: float in [-2.8,1.8]:
		var tip := at+flow*offset
		var ends := PackedVector2Array([tip-flow*3.4-side*3.8,tip,tip-flow*3.4+side*3.8])
		canvas.draw_polyline(ends,INK,3.6,true)
		canvas.draw_polyline(ends,FLOW,1.75,true)
