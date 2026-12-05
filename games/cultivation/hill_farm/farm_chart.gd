extends Control
signal map_requested
const Hill := preload("res://games/cultivation/hill_farm/hill_map.gd")
const Style := preload("res://games/cultivation/cultivation_ui_style.gd")
const FONT := preload("res://assets/ui_font.ttc")
const DORMANT_RIM := Color("c3afcc")
const ALERT_RED := Color("ff4859")
const VALLEY := Color("415d4a")
const SUMMIT := Color("859360")
const REALM_FLOOR := Color("636978")
var game
var expanded := false
var _frame := Style.hud_panel(Vector2.ZERO)
var _key := Style.surface(Style.INK,Style.GOLD,4,Vector2.ZERO)
var _reliefs := {}

func _ready() -> void:
	mouse_filter=MOUSE_FILTER_STOP
	mouse_default_cursor_shape=CURSOR_POINTING_HAND
	tooltip_text="M 展开或收起地图"

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if not event.pressed: map_requested.emit()
		accept_event()

func _draw() -> void:
	if not is_instance_valid(game) or not is_instance_valid(game.player) or size.y<50: return
	draw_style_box(_frame,Rect2(Vector2.ZERO,size))
	var plot:=Rect2(Vector2(4,4),size-Vector2(8,36))
	var mid:=plot.get_center()
	var span:=52.0 if game.realm>=0 else (Hill.SIZE.y+18.0 if expanded else 322.0)
	var zoom:=plot.size.y/span
	draw_texture_rect(_relief(plot.size,span),plot,false)
	if expanded and game.realm<0:
		var chart_bounds:=Rect2(mid-Hill.SIZE*zoom*.5,Hill.SIZE*zoom)
		draw_rect(chart_bounds,Color("dbcda165"),false,1.0)
	for i in range(1,6):
		var x:=plot.position.x+i*plot.size.x/6
		var y:=plot.position.y+i*plot.size.y/6
		draw_line(Vector2(x,plot.position.y),Vector2(x,plot.end.y),Color("efe1b41a"))
		draw_line(Vector2(plot.position.x,y),Vector2(plot.end.x,y),Color("efe1b41a"))
	if game.realm<0:
		for i in Hill.GATES.size():
			var gate: Vector2=mid+Hill.GATES[i]*zoom
			var road:=PackedVector2Array()
			for j in 20:
				road.append(mid+Hill.trail(i,Hill.GATES[i].length()*j/19.0)*zoom)
			draw_polyline(road,Color("43533c"),3.8,true)
			draw_polyline(road,Color("dcc18a"),1.8,true)
			for radius: float in Hill.BATTLE_RADII:
				var field:=mid+Hill.trail(i,radius)*zoom
				draw_arc(field,maxf(2.5,Hill.BATTLE_WIDTH*.5*zoom),0,TAU,20,Color("e7c78590"),1.1,true)
			var pass_position:=mid+Hill.pass_point(i)*zoom
			_draw_pass(pass_position,game.farm.barricades[i]>0)
			_draw_gate(gate,(game.home.gate_alert_mask & (1 << i))!=0)
			_caption(gate+Vector2(8,4),Hill.GATE_NAMES[i].left(1),12)
		for p: Vector2 in Hill.PLOTS:
			draw_rect(Rect2(mid+(p-Vector2(1.7,1.7))*zoom,Vector2(3.4,3.4)*zoom),Color("edc55e"))
		for i in game.farm.pad_count():
			draw_circle(mid+Hill.PADS[i]*zoom,2.4,Color("a4e4df") if game.farm.pads[i]!="" else Color("698f91"))
		for p: Vector2 in Hill.SHRINES: draw_circle(mid+p*zoom,2.2,Color("cfadef"))
		for mob in game.foes:
			draw_circle(mid+Vector2(mob.position.x,mob.position.z)*zoom,2,Color("ff654b"))
	else:
		for i in Hill.RELICS.size():
			if not (game.farm.supply_masks[game.realm] & (1 << i)):
				draw_circle(mid+Hill.RELICS[i]*zoom,3.5,Color("ffd576"))
		draw_circle(mid+Hill.RETURN*zoom,3.5,Color("b4dace"))
	var facing:=Vector2(-sin(game.yaw),-cos(game.yaw))
	var player_dot:Vector2=mid+Vector2(game.player.position.x,game.player.position.z)*zoom
	player_dot=player_dot.clamp(plot.position+Vector2.ONE*8,plot.end-Vector2.ONE*8)
	draw_circle(player_dot,7,Style.INK)
	draw_arc(player_dot,7,0,TAU,24,Style.PAPER,1,true)
	draw_colored_polygon(PackedVector2Array([player_dot+5*facing,player_dot-3*facing+3.4*facing.orthogonal(),player_dot-3*facing-3.4*facing.orthogonal()]),Style.PAPER)
	_caption(Vector2(11,20),"北",13)
	draw_line(Vector2(3,plot.end.y+1),Vector2(size.x-3,plot.end.y+1),Style.GOLD,1)
	var bottom:=size.y-11
	var area: String="萝莉宗" if game.realm<0 else Hill.SHRINE_NAMES[game.realm]
	draw_string(FONT,Vector2(13,bottom),("山域全图" if expanded else "舆图")+" · "+area,HORIZONTAL_ALIGNMENT_LEFT,-1,14,Style.PAPER)
	if expanded and game.realm<0:
		var pass_legend:=Vector2(size.x-174,bottom-4)
		_draw_pass(pass_legend,true)
		draw_string(FONT,pass_legend+Vector2(9,4),"隘口",HORIZONTAL_ALIGNMENT_LEFT,-1,12,Style.GOLD)
		var legend:=Vector2(size.x-110,bottom-4)
		_draw_gate(legend,true)
		draw_string(FONT,legend+Vector2(10,4),"来袭",HORIZONTAL_ALIGNMENT_LEFT,-1,12,Style.GOLD)
	draw_style_box(_key,Rect2(Vector2(size.x-37,size.y-26),Vector2(24,19)))
	draw_string(FONT,Vector2(size.x-31,bottom),"M",HORIZONTAL_ALIGNMENT_LEFT,-1,13,Style.GOLD)
	Style.draw_hud_corners(self,size)

func _relief(extent: Vector2, span: float) -> Texture2D:
	var key:=Vector2i(game.realm,roundi(extent.x))
	if _reliefs.has(key): return _reliefs[key]
	var width:=144 if expanded else 112
	var height:=roundi(width*extent.y/extent.x)
	var img:=Image.create_empty(width,height,false,Image.FORMAT_RGB8)
	var world_size:=Vector2(extent.x/extent.y,1)*span
	var map: Hill=game.map
	for y in height:
		for x in width:
			var point:=(Vector2((x+.5)/width,(y+.5)/height)-Vector2(.5,.5))*world_size
			if map.realm<0 and (absf(point.x)>Hill.SIZE.x*.5 or absf(point.y)>Hill.SIZE.y*.5):
				img.set_pixel(x,y,Style.INK)
				continue
			var elevation:=map.ground(point)
			var slope:=map.ground(point+Vector2(-1,-1))-elevation
			var pigment:=VALLEY.lerp(SUMMIT,smoothstep(0,32,elevation)) if map.realm<0 else REALM_FLOOR.lerp(VALLEY,.5+elevation*2)
			pigment=pigment.lerp(Color("949b8c"),smoothstep(38,93,elevation))
			var shadow:=clampf(.94+slope*.14,.76,1.10)
			if map.realm<0 and elevation>3:
				shadow-=.13*(1-smoothstep(0,.65,absf(wrapf(elevation,-3.0,3.0))))
			img.set_pixel(x,y,pigment*shadow)
	var texture:=ImageTexture.create_from_image(img)
	_reliefs[key]=texture
	return texture

func _caption(point: Vector2, caption: String, points: int) -> void:
	draw_string_outline(FONT,point,caption,HORIZONTAL_ALIGNMENT_LEFT,-1,points,3,Style.INK)
	draw_string(FONT,point,caption,HORIZONTAL_ALIGNMENT_LEFT,-1,points,Style.PAPER)

func _draw_pass(point: Vector2, fortified: bool) -> void:
	var box:=Rect2(point-Vector2(3.5,3.5),Vector2(7,7))
	draw_rect(box,Style.JADE if fortified else Color("273d35"))
	draw_rect(box,Style.GOLD,false,1.2)

func _draw_gate(center: Vector2, incoming: bool) -> void:
	if incoming:
		var pulse:=fmod(Time.get_ticks_msec()/1300.0,1.0)
		draw_circle(center,7.0,Color("38121d"))
		draw_arc(center,6.0+3.2*pulse,0,TAU,28,Color(ALERT_RED,.85*(1.0-pulse)),1.8,true)
		draw_circle(center,4.8,ALERT_RED)
		draw_circle(center,2.0,Color("ffdfca"))
	else:
		draw_circle(center,3.7,Color("201b2b"))
		draw_arc(center,3.7,0,TAU,24,DORMANT_RIM,1.3,true)
