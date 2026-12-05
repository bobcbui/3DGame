extends RefCounted

const View := preload("res://games/cultivation/cultivation_chapter_view.gd")
const Data := preload("res://games/cultivation/cultivation_data.gd")
const Ground := preload("res://games/cultivation/cultivation_site_ground.gd")
const STOVES := [Vector2(-1.25,-.4),Vector2(1.2,-.55),Vector2(.15,1.2)]
const HEARTH := Ground.FORGE_YARD
const BELL := Vector2(-4.15,-8.1)
const LAMP_LABELS := ["转动灯面，让光束照在刻星的石标上", "绕到对岸，观察灯匣在水中的倒影", "辨认哪一道光会被当成接应信号"]

static func anchor(world: Node3D, id: String, point: Vector2) -> Node3D:
	return View._anchor(world,id,Vector3(point.x,world.road_height_at(point.x,point.y),point.y))

static func bell(world: Node3D) -> Node3D:
	var root := anchor(world,"FerrySignalBell",BELL)
	var wood := View._paint(Color("634f3e"))
	var bronze := View._paint(Color("bb9862"))
	for x: float in [-.54,.54]:
		View._box(root,Vector3(x,.76,0),Vector3(.12,1.52,.14),wood)
	View._box(root,Vector3(0,1.52,0),Vector3(1.28,.13,.16),wood)
	View._drum(root,Vector3(0,1.24,0),.13,.27,.41,bronze,24)
	View._ring(root,.25,.29,1.04,bronze)
	View._drum(root,Vector3(0,.98,0),.05,.065,.16,wood,12)
	View._caption(root,"渡口旧钟",1.84,View.GOLD)
	return root

static func lamps(world: Node3D, point: Vector2, step: int, turn: int) -> Node3D:
	var root := anchor(world,"BeaconObservation",point)
	var bronze := View._paint(Color("786d5a"))
	var ice := View._paint(Color("93d6ed"),true)
	var gold := View._paint(Color("ffbe69"),true)
	var base: Vector2 = Data.site("way_beacon").point
	var tower := anchor(world,"SignalLens",base+Vector2(-3.,4.7))
	tower.reparent(root,true)
	View._drum(tower,Vector3.UP*.36,.16,.24,.72,bronze,8)
	var head := View._anchor(tower,"RotatingLens",Vector3.UP*.78)
	head.rotation.y = (turn-2)*PI/3. if step==0 else 0.
	View._box(head,Vector3.ZERO,Vector3(.37,.3,.35),bronze)
	View._box(head,Vector3(0,0,.19),Vector3(.22,.19,.04),gold)
	View._box(head,Vector3(0,0,.86),Vector3(.036,.036,1.34),gold)
	View._box(tower,Vector3(0,.49,1.60),Vector3(.29,.98,.23),bronze)
	View._box(tower,Vector3(0,.78,1.47),Vector3(.12,.12,.036),gold if turn==2 or step>0 else ice).rotation.z = PI/4.
	var signal_fire := anchor(world,"WatchFire",base+Vector2(2.4,3.3))
	signal_fire.reparent(root,true)
	View._drum(signal_fire,Vector3.UP*.46,.13,.19,.92,bronze,8)
	View._flame(signal_fire,Vector3.UP*.92,gold)
	View._caption(root,["刻星石标","对岸观测点","雪线辨灯"][step],1.7,View.VISIT)
	return root

static func snowmelt_pool(world: Node3D) -> void:
	var pool := Ground.BEACON_POOL
	var center := anchor(world,"SnowmeltReflection",pool)
	var bronze := View._paint(Color("786d5a"))
	var ice := View._paint(Color("93d6ed"),true)
	Ground.patch(world,center,"WetShore",pool,Vector2(2.10,1.52),-.12,Ground.soil(Color("5b5e51"),Color("a89b78")))
	var water := ShaderMaterial.new()
	water.shader = preload("res://games/cultivation/assets/beacon_pool.gdshader")
	Ground.patch(world,center,"LampReflection",pool,Vector2(1.88,1.31),-.12,water,.072)
	var source := anchor(world,"ColdLamp",pool+Vector2(.12,-1.0))
	source.reparent(center,true)
	View._drum(source,Vector3.UP*.75,.06,.10,1.5,bronze,8)
	View._drum(source,Vector3.UP*1.52,.13,.13,.31,ice,8)
	View._drum(source,Vector3.UP*1.72,.065,.23,.16,bronze,8)
	View._drum(source,Vector3.UP*1.34,.18,.14,.07,bronze,8)
	for side: float in [-1.,1.]:
		View._box(source,Vector3(side*.125,1.52,.03),Vector3(.025,.35,.025),bronze)
	var slate := View._paint(Color("798785"))
	slate.roughness = .57
	for i in 4:
		var at := pool+Vector2(-1.42-.28*sin(i*1.13),-.86+.49*i)
		var stones := Ground.Field.place(center,Ground.Field.Model.STONES,Ground.position_on(world,center,at,-.07),Vector3(.65,.64,.69),i*2.23,i)
		stones.name = "WetLedge%d"%i
		stones.material_override = slate
	for i in 3:
		var at := pool+Vector2(-2.12+.20*sin(i*2.1),-.57+i*.52)
		Ground.Field.place(center,Ground.Field.Model.FLOWERS,Ground.position_on(world,center,at),Vector3.ONE*.82,i*1.35,i)

static func stoves(world: Node3D, mask: int) -> Node3D:
	var root := anchor(world,"ApprenticeKilns",HEARTH)
	var iron := View._paint(Color("554944"))
	var copper := View._paint(Color("b47854"))
	var glow := View._paint(Color("ffa654"),true)
	for i in STOVES.size():
		var point: Vector2 = HEARTH+STOVES[i]
		var pot := View._anchor(root,"Kiln%d"%i,Vector3(STOVES[i].x,world.road_height_at(point.x,point.y)-root.position.y,STOVES[i].y))
		View._drum(pot,Vector3.UP*.25,.35,.20,.5,iron,12)
		View._ring(pot,.29,.37,.5,copper)
		if mask & (1<<i):
			View._flame(pot,Vector3.UP*.51,glow)
	View._caption(root,"赤砂坊 · 学徒试炉场",1.62,View.GOLD)
	return root

static func drying_rack(world: Node3D) -> Node3D:
	var root := anchor(world,"QinghengDryingRack",Data.Sect.PHARMACIST+Vector2(-1.02,-.39))
	var wood := View._paint(Color("866447"))
	for x: float in [-.69,.69]:
		View._box(root,Vector3(x,.76,0),Vector3(.08,1.52,.1),wood)
	View._box(root,Vector3(0,1.48,0),Vector3(1.6,.075,.08),wood)
	var stalk := View._paint(Color("7d8866"))
	var husk := View._paint(Color("e2dbc4"))
	for i in 3:
		var spray := View._anchor(root,"HungSpray%d"%i,Vector3((i-1)*.37,1.45,.03))
		spray.rotation.z = (i-1)*.14
		View._drum(spray,Vector3.DOWN*.28,.012,.015,.56,stalk,8)
		for j in 8:
			var grain := View._drum(spray,Vector3((1 if j%2 else -1)*.036,-.28-j*.036,0),.012,.047,.095,husk,8)
			grain.rotation.z = (.62 if j%2 else -.62)
	return root

