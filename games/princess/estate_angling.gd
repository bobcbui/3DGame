extends "res://games/princess/estate_activity.gd"

const SUN:=preload("res://games/princess/assets/outing_sunfish.glb")
const TROUT:=preload("res://games/princess/assets/outing_river_trout.glb")
const NAMES:=["金鳍湖鲫","红斑溪鳟"]
const TANK:=World.AQUARIUM
const BANKS:=[Vector2(0,88),World.Geo.BRIDGE]
var schools:Array[Dictionary]=[]
var tank:Node3D
var resident:Node3D
var shown:Dictionary={}
var rod:Node3D
var stem:Node3D
var tip:Node3D
var line:MeshInstance3D
var spool:ImmediateMesh
var bobber:Node3D
var stage:=""
var selected:=0
var clock:=0.0
var fight_time:=0.0
var tension:=0.0
var distance_left:=0.0
var holding:=false
var phase:=0.0
var origin:=Vector2.ZERO
var landing:=Vector3.ZERO
var rng:=RandomNumberGenerator.new()

func setup(session) -> void:
	super.setup(session)
	rng.randomize()
	tank=prop(preload("res://games/princess/assets/outing_aquarium.glb"),TANK)
	game.estate.solid(tank,Vector3(0,.58,0),Vector3(1.83,1.16,.76))
	label_at("客厅水族缸",TANK,1.65,6)
	var bridge:=World.Geo.BRIDGE
	var water_y:=World.Geo.river_level(bridge.y)
	for spot: Vector3 in [Vector3(-6.5,.40,94),Vector3(6.5,.40,96),Vector3(bridge.x-3,water_y,bridge.y-5),Vector3(bridge.x+4,water_y,bridge.y+6)]:
		var model:=0 if schools.size()<2 else 1
		var parent:=Node3D.new()
		parent.position=spot
		game.estate.outside.add_child(parent)
		var fishies:Array[Node3D]=[]
		for j in 3:
			fishies.append(World.Landmark.place(parent,SUN if model==0 else TROUT,Vector3.ZERO,j,.34+.06*j))
		var ring:=MeshInstance3D.new()
		var ripple:=TorusMesh.new()
		ripple.inner_radius=.93
		ripple.outer_radius=1.0
		ripple.rings=32
		ripple.ring_segments=4
		ring.mesh=ripple
		var paint:=StandardMaterial3D.new()
		paint.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		paint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		paint.albedo_color=Color(.76,.96,.9,.56)
		ring.material_override=paint
		ring.position.y=.05
		parent.add_child(ring)
		schools.append({"point":spot,"fish":fishies,"ring":ring,"species":model})
	for i in BANKS.size(): label_at("木桥垂钓" if i else "湖畔垂钓",BANKS[i],1.75,15)
	rod=preload("res://games/princess/assets/outing_rod_grip.glb").instantiate()
	game.camera.add_child(rod)
	rod.position=Vector3(.24,-.44,-.56)
	rod.rotation=Vector3(-1.02,.12,-.14)
	stem=preload("res://games/princess/assets/outing_rod_tip.glb").instantiate()
	rod.add_child(stem)
	stem.position.y=.54
	tip=preload("res://games/princess/assets/outing_rod_tip.glb").instantiate()
	stem.add_child(tip)
	tip.position.y=.59
	tip.scale=Vector3(.73,1,.73)
	line=MeshInstance3D.new()
	spool=ImmediateMesh.new()
	line.mesh=spool
	var silk:=StandardMaterial3D.new()
	silk.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	silk.albedo_color=Color("ecdfb8")
	line.material_override=silk
	game.estate.outside.add_child(line)
	bobber=World.Landmark.place(game.estate.outside,preload("res://games/princess/assets/outing_float.glb"),Vector3.ZERO)
	stop()
	display(game.inventory.preference("aquarium_fish",{}))

func active() -> bool: return not stage.is_empty()

func bank() -> int:
	for i in BANKS.size():
		if here().distance_to(BANKS[i])<(15.0 if i==1 else 7.5): return i
	return -1

func cast(index: int) -> void:
	if index not in range(schools.size()) or ride()!=0 or bank()!=floori(index/2.0) or game.indoors: return
	if game.outings.photos.viewing: game.outings.photos.toggle()
	selected=index
	origin=here()
	phase=rng.randf_range(0,TAU)
	clock=rng.randf_range(1.2,2.8)
	stage="waiting"
	holding=false
	tension=.32
	fight_time=0
	distance_left=1
	game._clear_weapon_input()
	game._show("")
	game.weapon_hand.hide()
	rod.show()
	bobber.show()
	line.show()
	var target: Vector3=schools[index].point
	if index<2:
		landing=Vector3(signf(target.x)*2.7,target.y,91.0)
	else:
		landing=Vector3(clampf(origin.x,BANKS[1].x-5,BANKS[1].x+5),target.y,BANKS[1].y+signf(target.z-BANKS[1].y)*3.75)
	game._update_camera(1)
	var look:Vector3=target-game.camera.global_position
	game.yaw=atan2(-look.x,-look.z)
	game.pitch=-atan2(look.y,Vector2(look.x,look.z).length())
	game._update_camera(1)
	note("浮漂下沉时按左键提竿")

func press(down: bool) -> void:
	holding=down
	if down and stage=="bite":
		stage="reeling"
		clock=28
	elif down and stage=="waiting":
		note("鱼还没咬钩，先等浮漂下沉")

func step(delta: float) -> void:
	var t:=Time.get_ticks_msec()*.001
	for i in schools.size():
		var school:Dictionary=schools[i]
		var at: Vector3=school.point
		if here().distance_squared_to(Vector2(at.x,at.z))>115*115: continue
		var ripple: MeshInstance3D=school.ring
		ripple.scale=Vector3.ONE*(.57+fmod(t*.36+i*.29,1.0)*.79)
		for j in 3:
			var angle:=t*.57+j*TAU/3+i
			var fish:Node3D=school.fish[j]
			fish.position=Vector3(cos(angle)*(.55+j*.13),.015+sin(angle*1.6)*.045,sin(angle)*.53)
			fish.rotation.y=atan2(-sin(angle)*.74,cos(angle)*.53)
	if is_instance_valid(resident) and here().distance_to(TANK)<14:
		resident.position=Vector3(sin(t*.60)*.46,.86+.04*cos(t),cos(t*.60)*.16)
		resident.rotation.y=atan2(cos(t*.60)*.46,-sin(t*.60)*.16)
	if not active(): return
	if here().distance_to(origin)>3.0 or game.indoors or ride()!=0:
		stop("已收竿")
		return
	clock-=delta
	if stage=="waiting" and clock<=0:
		stage="bite"
		clock=2.7
		note("浮漂下沉了 · 左键提竿")
	elif stage=="bite" and clock<=0:
		stop("鱼松口了，可再次抛竿")
	elif stage=="reeling":
		fight_time+=delta
		var pulling:=.5+.5*sin(fight_time*1.6+phase)
		tension=clampf(tension+delta*((.095+.51*pulling) if holding else -(.28+.15*(1-pulling))),0,1)
		distance_left=clampf(distance_left+delta*(-.21 if holding else .035),0,1)
		if tension>=.99 or clock<=0: stop("鱼挣脱了 · 大幅弯竿时松线")
		elif distance_left<=.001: land_fish()
	if not active(): return
	stem.rotation.x=-.16-tension*.57
	tip.rotation.x=-.12-tension*.73
	var end:Vector3=schools[selected].point
	if stage=="reeling": end=end.lerp(landing,1-distance_left)
	bobber.position=end+Vector3(sin(t*2)*.15,-.14 if stage=="bite" else .018+.032*cos(t*4),.05*sin(t))
	spool.clear_surfaces()
	spool.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	var start:=tip.to_global(Vector3.UP*.6)
	spool.surface_add_vertex(start)
	spool.surface_add_vertex(start.lerp(bobber.position,.48)-Vector3.UP*(.22*(1-tension)))
	spool.surface_add_vertex(bobber.position)
	spool.surface_end()

func land_fish() -> void:
	var species:=int(schools[selected].species)
	var length:=snappedf(rng.randf_range(16,32) if species==0 else rng.randf_range(36,70),.1)
	var caught:={"species":species,"length":length,"catcher":name_of(local_id()),"site":"游艇码头" if species==0 else "河谷石桥","time":Time.get_datetime_string_from_system(false,true)}
	var data:Dictionary=game.inventory.snapshot()
	var logbook:Dictionary=data.settings.get("fishing_log",{})
	var key:=str(species)
	var stats:Dictionary=logbook.get(key,{"count":0,"best":{}})
	stats.count=int(stats.count)+1
	stats.last=caught
	if length>float(stats.best.get("length",0)): stats.best=caught
	logbook[key]=stats
	data.settings.fishing_log=logbook
	if data.settings.get("aquarium_fish",{}).is_empty(): data.settings.aquarium_fish=caught
	if game.inventory.commit(data)!=OK:
		stop("渔获存档未能写入")
		return
	if host_world():
		display(data.settings.aquarium_fish)
		share("aquarium",shown)
	stop("%s · %.1f 厘米 · 已记入渔获手册" % [NAMES[species],length])

func display(row: Dictionary) -> void:
	shown=row.duplicate(true)
	if is_instance_valid(resident):
		resident.hide()
		resident.queue_free()
	resident=null
	if shown.is_empty(): return
	var species:=clampi(int(shown.species),0,1)
	resident=World.Landmark.place(tank,SUN if species==0 else TROUT,Vector3(0,.85,0),PI/2,clampf(float(shown.length)/98,.23,.65))

func choose(row: Dictionary) -> void:
	if not host_world(): return
	if game.inventory.set_preference("aquarium_fish",row):
		display(row)
		share("aquarium",shown)
		refresh("fishing")

func stop(message: String="") -> void:
	var was_active:=active()
	stage=""
	holding=false
	if rod: rod.hide()
	if bobber: bobber.hide()
	if line: line.hide()
	if was_active:
		game._equip(game.combat.equipped)
		if not message.is_empty(): note(message)

func status() -> String:
	if stage=="reeling": return "收线 %d%% · 张力 %d%% · %s" % [roundi((1-distance_left)*100),roundi(tension*100),"松开左键" if tension>.67 else "按住左键收线"]
	if stage=="bite": return "鱼咬钩了 · 左键提竿"
	return "观察浮漂 · F 收竿" if active() else ""

func panel() -> void:
	var place:=bank()
	if place>=0 and ride()==0:
		for i in 2:
			action(["向左侧水纹抛竿","向右侧水纹抛竿"][i],cast.bind(place*2+i))
	else:
		action("导航到游艇码头",navigate.bind(BANKS[0],"码头钓位"))
		action("导航到河谷石桥",navigate.bind(BANKS[1],"石桥钓位"))
	paragraph("咬钩时按下左键，按住收线，鱼拉紧钓线时松开。")
	if not shown.is_empty():
		paragraph("客厅鱼缸 · %s %.1f 厘米 · %s 钓于%s" % [NAMES[int(shown.species)],shown.length,shown.catcher,shown.site])
	var logbook:Dictionary=game.inventory.preference("fishing_log",{})
	for k: String in logbook:
		var record: Dictionary=logbook[k]
		paragraph("%s · 已钓 %d 尾 · 最长 %.1f 厘米" % [NAMES[int(k)],int(record.count),float(record.best.length)])
		if host_world():
			action("养入最长的一尾",choose.bind(record.best))
			if record.last!=record.best: action("养入最近的一尾",choose.bind(record.last))
