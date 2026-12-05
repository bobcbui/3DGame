extends Control

const FONT := preload("res://assets/ui_font.ttc")
var has_stock := false
var has_beam := false
var accepted := false

func _draw() -> void:
	var w:=size.x
	var ink:=Color("f5e0b2")
	var ground:=Color("5d7b6c")
	var gold:=Color("edbd72")
	var jade:=Color("a0e1c3")
	draw_rect(Rect2(Vector2.ZERO,size),Color("284943"))
	var a:=Vector2(w*.14,42)
	var b:=Vector2(w*.85,48)
	var bottom:=Vector2(w*.51,81)
	var land:=PackedVector2Array([Vector2(0,37),a,a+Vector2(12,18),bottom+Vector2(-18,12),bottom+Vector2(33,12),b+Vector2(-8,12),b,Vector2(w,44),Vector2(w,size.y),Vector2(0,size.y)])
	draw_colored_polygon(land,ground)
	draw_dashed_line(a,b,ink,1.6,5,true)
	var beam_center:=a.lerp(b,.5) if has_beam else bottom
	draw_line(beam_center-Vector2(w*.18,1),beam_center+Vector2(w*.18,1),gold,5,true)
	for p in [a,b]:
		draw_line(p-Vector2(0,5),p+Vector2(0,10),ink,4,true)
		draw_circle(p,4,jade if accepted else gold)
	draw_string(FONT,Vector2(10,23),"南座 · 杉材"+("已备" if has_stock else "待选"),HORIZONTAL_ALIGNMENT_LEFT,-1,15,ink)
	draw_string(FONT,Vector2(0,24),"引藤回梁" if not has_beam else "旧梁归槽",HORIZONTAL_ALIGNMENT_CENTER,w,15,gold)
	draw_string(FONT,Vector2(0,24),"北榫 · "+("已验收" if accepted else "验收处"),HORIZONTAL_ALIGNMENT_RIGHT,w-12,15,ink)
