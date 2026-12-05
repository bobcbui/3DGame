extends Control
const Ridge := preload("res://games/cultivation/cultivation_pine_ridge.gd")
const FONT := preload("res://assets/ui_font.ttc")
const GOLD := Color("eed399")
var discovered := {}
var here := Vector2.INF

func has_marks() -> bool:
	for id in Ridge.MARKS:
		if discovered.has(id): return true
	return false

func _ready() -> void:
	custom_minimum_size=Vector2(320,150)
	size_flags_horizontal=Control.SIZE_EXPAND_FILL

func chart(at: Vector2) -> Vector2:
	return Vector2(24+(at.x-833)/110*(size.x-68),34+(at.y+114)*2.10)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("29463f"))
	draw_string(FONT,Vector2(12,21),"断松岭 · 探访手记",HORIZONTAL_ALIGNMENT_LEFT,-1,15,GOLD)
	for route: Array in [Ridge.LOW,Ridge.HIGH,Ridge.SHORT]:
		if route==Ridge.SHORT and not discovered.has("breached"): continue
		if route==Ridge.HIGH and not discovered.has("crossed"): continue
		if route==Ridge.LOW and not (discovered.has("mill") and discovered.has("fork")): continue
		var line:=PackedVector2Array()
		for p: Vector2 in route: line.append(chart(p))
		draw_polyline(line,Color("839684"),1.4,true)
	for id: String in Ridge.MARKS:
		if not discovered.has(id): continue
		var entry: Array=Ridge.MARKS[id]
		var at:=chart(entry[0])
		draw_circle(at,3.6,GOLD)
		var x:=clampf(at.x-27,4,size.x-81)
		var offset: float={"mill":-8,"wall":-6,"falls":19,"bridge":24,"ladder":14,"fork":-8}.get(id,14)
		draw_string(FONT,Vector2(x,at.y+offset),entry[1],HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("f7ecd5"))
	if Ridge.LOCAL.has_point(here): draw_circle(chart(here),3,Color("a1eee1"))
