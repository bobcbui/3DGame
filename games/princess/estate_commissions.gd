extends "res://games/princess/estate_activity.gd"

const STEWARD:=World.STEWARD
const WHARF:=Vector2(-1.5,69)
const FLOWERS:=preload("res://games/princess/assets/outing_flowers.glb")
const PORCELAIN:=preload("res://games/princess/assets/outing_porcelain.glb")
const FLOWER_LIFE:=420.0
var order: Dictionary={}
var freight:Node3D
var cracks:MeshInstance3D
var last_point:=Vector2.INF
var last_speed:=0.0
var checkpoint:=0.0
var condition:=100.0
var steward:MorphAvatar
var steward_idle:=0.0

func setup(session) -> void:
	super.setup(session)
	var profile:Dictionary=game.Profile.seeded_character("lakeside-steward",{"gender":"male","name":"管家安德","body_height":58,"wardrobe":{"top":"night_jacket","pants":"cargo","shoes":"ink_shoes"}})
	steward=MorphAvatar.spawn_in_world(game.estate.outside,profile,.2,1)
	steward.position=ground(STEWARD)
	steward.animate(.1,0,true)
	label_at("安德 · 庄园管家",STEWARD,2.15,18)
	prop(FLOWERS,World.STABLE_SITE+Vector2(-2,3.1),.22)
	prop(PORCELAIN,World.GARAGE+Vector2(-3.4,5.4),-.31)
	label_at("码头收货处",WHARF,1.7,15)
	order=game.inventory.preference("steward_order",{}).duplicate(true)
	if not order.is_empty():
		condition=float(order.get("condition",100))
		if order.get("stage")=="loaded" and order.kind=="china":
			# The player returns home on reload; the packed crate waits at its pickup.
			order.stage="pickup"
			game.inventory.set_preference("steward_order",order)
	last_point=here()

func pickup() -> Vector2:
	return World.STABLE_SITE+Vector2(-2,3.1) if order.kind=="flowers" else World.GARAGE+Vector2(0,8.7)

func destination() -> Vector2:
	return World.Geo.CAMPS[1] if order.kind=="flowers" else WHARF

func accept(kind: String) -> void:
	if not order.is_empty() or kind not in ["flowers","china"] or here().distance_to(STEWARD)>4: return
	var next:={"kind":kind,"id":Bag.make_id(),"stage":"pickup","condition":100.0,"started":0,"previous":game.activities.selected_vehicle,"loan":false}
	if not game.inventory.set_preference("steward_order",next): return
	order=next
	condition=100
	navigate(pickup(),"取货处")

func load_cargo() -> void:
	if order.get("stage")!="pickup" or here().distance_to(pickup())>11: return
	if order.kind=="flowers" and not game.mounted:
		note("骑上栗子再到马厩取花")
		return
	var next:=order.duplicate(true)
	if order.kind=="china":
		if game.mounted or (game.activities.car and game.activities.selected_vehicle!="touring"):
			note("请先下马或停车下车，再领取托运旅行车")
			return
		next.loan=game.inventory.count(Bag.TOURING)==0
		next.previous=game.activities.selected_vehicle if not next.loan or game.activities.selected_vehicle!="touring" else "rose"
	next.stage="loaded"
	next.started=Time.get_unix_time_from_system()
	if not game.inventory.set_preference("steward_order",next): return
	order=next
	if order.kind=="china" and not game.activities.car:
		game.activities.select_vehicle(game,"touring",not bool(order.loan))
		game.activities.kart.position=ground(pickup())+Vector3.UP*.07
		game.activities.kart.rotation.y=PI
		game.activities.enter_car(game)
	last_speed=0
	last_point=here()
	show_freight()
	navigate(destination(),"河谷营地" if order.kind=="flowers" else "码头收货处")

func show_freight() -> void:
	if is_instance_valid(freight): return
	var flowers:bool=order.kind=="flowers"
	var parent:Node3D=game.horse if flowers else game.activities.kart
	freight=World.Landmark.place(parent,FLOWERS if flowers else PORCELAIN,Vector3(-.29,1.62,-.45) if flowers else Vector3(.0,1.53,.28),0,.82 if flowers else 1.0)
	if not flowers:
		var split:=ImmediateMesh.new()
		var ink:=StandardMaterial3D.new()
		ink.albedo_color=Color("573e39")
		split.surface_begin(Mesh.PRIMITIVE_LINE_STRIP,ink)
		for v in [Vector3(.20,.50,.071),Vector3(.24,.44,.111),Vector3(.21,.40,.15),Vector3(.25,.35,.155)]: split.surface_add_vertex(v)
		split.surface_end()
		cracks=MeshInstance3D.new()
		cracks.mesh=split
		freight.add_child(cracks)
		cracks.visible=condition<85

func step(delta: float) -> void:
	if here().distance_squared_to(STEWARD)<24*24:
		steward_idle+=delta
		if steward_idle>=.08:
			steward.animate(steward_idle,0,true)
			steward_idle=0
	if order.get("stage")!="loaded": return
	var at:=here()
	if last_point.is_finite() and last_point.distance_to(at)>52:
		return_to_pickup("货物已送回取货处")
		return
	last_point=at
	if order.kind=="flowers":
		condition=clampf(100.0*(1.0-(Time.get_unix_time_from_system()-float(order.started))/FLOWER_LIFE),0,100)
		if condition<=0:
			discard("花束已萎蔫，管家可以重新备货")
			return
		if game.mounted: show_freight()
	else:
		if not game.activities.car: return
		if game.activities.selected_vehicle!="touring":
			return_to_pickup("瓷器已移回车馆")
			return
		show_freight()
		var speed:=absf(float(game.activities.speed))
		var braking:=maxf(0,last_speed-speed-delta*13.0)
		var rough:=World.Geo.on_road(at,World.CART_SHORTCUT,3.2)
		var rattling:=maxf(0,speed-6.5)*delta*(.65 if rough else 0.0)
		condition=clampf(condition-braking*1.2-rattling,0,100)
		cracks.visible=condition<85
		last_speed=speed
		checkpoint+=delta
		if checkpoint>=2.0 and absf(float(order.condition)-condition)>.3:
			persist()
			checkpoint=0

func persist() -> void:
	if order.get("stage")=="loaded" and order.kind=="china":
		var next:=order.duplicate(true)
		next.condition=condition
		if game.inventory.set_preference("steward_order",next): order=next

func clear_gear() -> void:
	if is_instance_valid(freight):
		freight.hide()
		freight.queue_free()
	freight=null
	cracks=null
	if order.get("loan",false) and game.activities.selected_vehicle=="touring":
		if game.activities.car: game.activities.leave_car(game)
		game.activities.select_vehicle(game,str(order.get("previous","rose")),false)

func return_to_pickup(message: String) -> void:
	var next:=order.duplicate(true)
	next.stage="pickup"
	next.condition=condition
	if game.inventory.set_preference("steward_order",next):
		clear_gear()
		order=next
		last_point=here()
		note(message)

func discard(message: String="托运已取消") -> void:
	if order.is_empty(): return
	if game.inventory.set_preference("steward_order",{}):
		clear_gear()
		order={}
		game._show("")
		note(message)

func deliver() -> void:
	if order.get("stage")!="loaded" or here().distance_to(destination())>8: return
	if (order.kind=="flowers" and not game.mounted) or (order.kind=="china" and (not game.activities.car or game.activities.selected_vehicle!="touring")):
		note("请带着装货的坐骑或旅行车到收货处")
		return
	var kits:=3 if condition>=80 else (2 if condition>=45 else 1)
	if condition<=0: kits=0
	var next:Dictionary=game.inventory.snapshot()
	var token:="courier/"+str(order.id)
	if next.awards.has(token) or (kits>0 and not Bag.adjust(next,Bag.AID_KIT,kits)): return
	next.awards[token]=true
	next.settings.steward_order={}
	var logbook:Dictionary=next.settings.get("courier_records",{})
	logbook[order.kind]={"quality":roundi(condition),"kits":kits,"count":int(logbook.get(order.kind,{}).get("count",0))+1}
	next.settings.courier_records=logbook
	if game.inventory.commit(next)!=OK: return
	clear_gear()
	order={}
	game._show("")
	note("交货完成 · 品质 %d%% · 收到 %d 份急救包" % [roundi(condition),kits])

func status() -> String:
	if order.is_empty(): return ""
	if order.stage=="pickup": return "管家托运 · 到%s取货" % ("马厩" if order.kind=="flowers" else "车馆")
	return "%s %d%% · 收货处 %d 米" % ["花束新鲜度" if order.kind=="flowers" else "瓷器完好度",roundi(condition),roundi(here().distance_to(destination()))]

func panel() -> void:
	if order.is_empty():
		paragraph("鲜花由栗子送到深林河谷。瓷器从车馆运至码头，管家可提供旅行车。交货品质决定补给份数。")
		var near:=here().distance_to(STEWARD)<=4
		action("接取鲜花托运",accept.bind("flowers"),near)
		action("接取瓷器托运",accept.bind("china"),near)
		if not near: action("拜访管家安德",navigate.bind(STEWARD,"管家安德"))
	else:
		paragraph(status())
		if order.stage=="pickup":
			action("装载鲜花" if order.kind=="flowers" else "领取旅行车并装箱",load_cargo,here().distance_to(pickup())<11)
			action("标记取货处",navigate.bind(pickup(),"取货处"))
		else:
			action("向收货人交货",deliver,here().distance_to(destination())<8)
			action("标记收货处",navigate.bind(destination(),"收货处"))
		action("退回托运货物",discard)
	for k in game.inventory.preference("courier_records",{}):
		var record:Dictionary=game.inventory.preference("courier_records",{})[k]
		paragraph("%s · 已送 %d 单 · 上次品质 %d%%，获得 %d 份补给" % ["鲜花" if k=="flowers" else "瓷器",int(record.count),int(record.quality),int(record.kits)])
