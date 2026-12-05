extends Control

const District := preload("res://games/shooter/ruin_map.gd")
const PAPER := Color("b1d4d1")
var district: District
var game
var point:=Vector3.ZERO
var heading:=0.0

func _ready() -> void:
	custom_minimum_size=Vector2(112,117)
	mouse_filter=MOUSE_FILTER_IGNORE

func locate(world_position: Vector3, yaw: float) -> bool:
	var changed:=not point.is_equal_approx(world_position)
	if changed or absf(angle_difference(heading,yaw))>.003:
		point=world_position
		heading=yaw
		queue_redraw()
	return changed

func section() -> String:
	if district.structure.is_wading(point): return "中央水池"
	if point.y>=district.structure.roof_height-.35: return "三层高台"
	if absf(point.y-district.deck_height)<.35: return "二层回廊"
	if point.y>.42: return "斜坡通道"
	return "废墟街面"

func _draw() -> void:
	if not is_instance_valid(district): return
	var factor:=minf((size.x-8)/district.bounds.size.x,(size.y-8)/district.bounds.size.y)
	var zero:=size*.5-district.bounds.get_center()*factor
	var plot:=Rect2(zero+district.bounds.position*factor,district.bounds.size*factor)
	draw_rect(plot,Color("27383b"))
	draw_rect(plot,PAPER,false,1.0)
	for shape in district.lower_cover:
		draw_rect(Rect2(zero+shape.position*factor,shape.size*factor),Color("596260"))
	var structure := district.structure
	var pool := structure.pool
	var outline := Rect2(zero + pool.position * factor, pool.size * factor)
	draw_rect(outline, Color("286b70"))
	draw_rect(outline, Color("61a6ac"), false, 1.0)
	var current := clampi(roundi(point.y / district.deck_height), 0, 2)
	for deck: Dictionary in structure.decks.values():
		var bounds := District.Structure.footprint(deck.rect)
		var stage := roundi((float(deck.y[0]) + float(deck.y[1])) * .5 / district.deck_height)
		var tint: Color = [Color("7fbda7"),Color("d0bc72"),Color("ace2ea")][stage]
		var plot_deck := Rect2(zero + bounds.position * factor, bounds.size * factor)
		draw_rect(plot_deck, Color(tint, .31 if stage == current else .15))
		draw_rect(plot_deck, Color(tint, .95 if stage == current else .53), false, 1.0)
	var ledge := structure.jump_tip()
	draw_circle(zero + Vector2(ledge.x,ledge.z) * factor, 2.4, Color("a4f1ee"), true, -1, true)
	for lane in district.gate_points.size():
		var gate:=district.gate_points[lane]
		var loc:=zero+Vector2(gate.x,gate.z)*factor
		var incoming: bool=game.gate_hot(lane)
		draw_circle(loc,4.0 if incoming else 2.8,Color("ff6b58") if incoming else Color("987562"),true,-1,true)
	for enemy in game.enemies:
		draw_circle(zero+Vector2(enemy.position.x,enemy.position.z)*factor,3.2 if enemy.is_boss() else 1.5,Color("ffb865"))
	for supply in district.supply_points:
		draw_rect(Rect2(zero+Vector2(supply.x,supply.z)*factor-Vector2.ONE*2,Vector2.ONE*4),Color("9ce8d7"))
	var turret:=district.emplacement.position
	var station:=zero+Vector2(turret.x,turret.z)*factor
	draw_colored_polygon(PackedVector2Array([station+Vector2(0,-5),station+Vector2(5,0),station+Vector2(0,5),station+Vector2(-5,0)]),Color("ffdf96"))
	var center:=zero+Vector2(point.x,point.z)*factor
	var forward:=Vector2(-sin(heading),-cos(heading))
	draw_colored_polygon(PackedVector2Array([center+forward*6.5,center-forward*4+forward.orthogonal()*4,center-forward*4-forward.orthogonal()*4]),Color("fff0bc"))
