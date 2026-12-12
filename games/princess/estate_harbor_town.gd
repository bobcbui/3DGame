extends RefCounted

const Plan := preload("res://games/princess/estate_harbor_plan.gd")
const Kit := preload("res://games/princess/estate_atlas_crossings.gd")
const Market := preload("res://games/princess/estate_market_scenery.gd")
const OldPort := preload("res://games/princess/estate_old_port.gd")
const GardenWorkshops := preload("res://games/princess/estate_garden_workshops.gd")
const RooftopsLibrary := preload("res://games/princess/estate_roofs_library.gd")
const InnWarehouse := preload("res://games/princess/estate_inn_warehouse.gd")
const NightStreets := preload("res://games/princess/estate_night_streets.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Boat := preload("res://games/princess/assets/atlas_lake_ferry.glb")
const House := preload("res://games/princess/assets/atlas_canal_house.glb")
const Inn := preload("res://games/princess/assets/atlas_lantern_inn.glb")
const Scribes := preload("res://games/princess/assets/atlas_scribes_house.glb")
const Archive := preload("res://games/princess/assets/atlas_port_arcade.glb")
const Oak := preload("res://games/princess/assets/lakeside_round_oak.glb")
const Master := preload("res://games/princess/assets/atlas_harbormaster.glb")
const Ochre := preload("res://games/princess/assets/atlas_ochre_market_stall.glb")
const Sage := preload("res://games/princess/assets/atlas_sage_market_stall.glb")
const FlowerBed := preload("res://games/princess/assets/atlas_port_flower_bed.glb")
const GOODS := preload("res://games/princess/assets/outing_porcelain.glb")
const HOUSE_TYPES := [House,Inn,Scribes]
const HOUSE_SIZE := [Vector2(8.8,7.8),Vector2(11.2,9.1),Vector2(7.25,7.3)]
const LOTS := [
	[-54.85,-48.7,0,.10,.81],[-55.6,-21.1,2,PI*.5,1.00,-.59],[-35,-11.5,0,-PI*.5,1.06,.70],[-20,-11,2,0,.95],
	[22,-12,2,.02,1.0],[31.55,-10.3,0,.01,.94],
	[64,-26,2,-.24,1.03],[76,-10,0,-.05,.92],[-58.2,9,0,3.11,.95],[-56,34,2,1.61,.91],
	[-18,-26,1,3.14,.93],[-10,41,2,3.19,.96],[14,41,0,3.11,1.02],[29,36,0,3.18,.95],
	[66,40,2,3.10,.91],[87,31,0,-1.27,1.09],
	[-39.65,-53.6,1,.12,.91],[-29.9,-49.5,0,.06,1.05],[10,-60.0,0,.12,.92],
	[27,-61.6,2,-.06,1.15],[49,-53.4,1,.05,1.08],
	[-57.1,-35.8,0,PI*.5,1.08,.33],[-34.75,-30.4,1,-PI*.5,.93,-.80],[-35.5,-40,2,-PI*.5,.91,.29],
	[-86.0,-34.3,2,PI*.5,.9],[-86.2,-11.4,0,PI*.5,.88],[-86.8,4.1,1,PI*.5,.81],[-85.3,21.6,2,PI*.5,.93],
]

var moored: Array[Node3D] = []
var staff: Array[MorphAvatar] = []
var speakers := {}
var _elapsed := 0.0
var garden_workshops := GardenWorkshops.new()
var inn_warehouse := InnWarehouse.new()

func build(world) -> void:
	var center := Node3D.new()
	center.name = "LakeHarborTown"
	world.outside.add_child(center)
	for lot: Array in LOTS: _house(world,center,lot)
	for row: Array in [[-51,9.0,.12,1],[-43,8.8,.04,0],[-27,9.6,-.06,1],[-21,10.7,-.16,0]]:
		var at := Plan.town+Vector2(row[0],row[1])
		var stall: Node3D = world.Landmark.place(center,Ochre if int(row[3])==0 else Sage,world.ground(at),row[2])
		world.solid(stall,Vector3(0,.45,.45),Vector3(3.24,.90,1.03))
	for row: Array in [[76,33,PI*.5],[84,28,PI*.5]]:
		var arch: Node3D = world.Landmark.place(center,Archive,world.ground(Plan.town+Vector2(row[0],row[1])),row[2],.82)
		for side: float in [-1.0,1.0]:
			world.solid(arch,Vector3(side*3.24,1.84,0),Vector3(.77,3.68,1.44))
	for i in Plan.Layout.data.causeway.size()-1:
		var raw: Array = Plan.Layout.data.causeway[i]
		var point := Plan.Atlas.to_world(Vector2(raw[0],raw[1]))+Vector2(1,-8)
		world._place_lantern(point,true)
	for p: Vector2 in [Vector2(-55,4.8),Vector2(-28,5.3),Vector2(-12,4.6),Vector2(6,-5.0),Vector2(24,4.4),Vector2(44,4.8),
		Vector2(65,-4.5),Vector2(-55,11),Vector2(-23.9,11.3),Vector2(-6,24),Vector2(56.3,-21),Vector2(75,25)]:
		world._place_lantern(Plan.town+p)
	for name: String in Plan.places:
		var p: Vector2 = Plan.places[name]
		if name=="老城高低巷": p = Plan.hillside_lane[0]+Vector2(-3.4,.38)
		if name=="运河拱廊": p = Plan.canal_walk[0]+Vector2(1.91,.77)
		if name=="花圃小广场": p = Plan.garden_site("circle")+Vector2(-8.9,7.65)
		if name=="工坊后街": p = Plan.workshop_site("forge")+Vector2(4.8,-2.95)
		if name=="坡城屋顶步道":
			world._placard(center,name,Vector3(Plan.town.x-25.42,18.45,Plan.town.y-39.98),Color("ffefd2"),23.0)
			continue
		if name=="图书院天井": p += Vector2(-4.62,8.26)
		if name=="暖灯客栈庭院": p = Plan.inn_site("gate")+Vector2(-1.45,3.40)
		if name=="港城仓库外廊": p = Plan.town+Vector2(112.76,-10.02)
		if name=="灯火集市巷":
			world._placard(center,name,world.ground(Plan.town+Vector2(24.0,8.89))+Vector3.UP*1.91,Color("ffefd2"),16.0)
			continue
		world._placard(center,name,world.ground(p)+Vector3.UP*2.65,Color("ffefd2"),30.0)
	_people(world,center)
	Market.build(world,center)
	OldPort.build(world,center)
	garden_workshops.build(world,center)
	RooftopsLibrary.build(world,center)
	inn_warehouse.build(world,center)
	NightStreets.build(world,center)
	_district_plants(world,center)
	_build_docks(world,center)

func _house(world,center: Node3D,lot: Array) -> void:
	var at := Plan.town+Vector2(lot[0],lot[1])
	var skin := int(lot[2])
	var scale := maxf(lot[4],world.Landmark.TOWN_SCALE)
	var model: Node3D = world.Landmark.place(center,HOUSE_TYPES[skin],world.ground(at),lot[3],scale)
	var foot: Vector2 = HOUSE_SIZE[skin]
	world.solid(model,Vector3(0,2.58,0),Vector3(foot.x,7.55,foot.y))
	world._finish_stone(model)
	world.lighting.bind_windows(model)
	if lot.size()>5: OldPort.add_bay(world,model,foot.y,lot[5])
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		part.visibility_range_end = 720.0

func _district_plants(world,root: Node3D) -> void:
	for offset: Vector2 in [Vector2(-57.0,13.55),Vector2(-49,4.2),Vector2(58.3,-23.2),
		Vector2(24,-31),Vector2(-62,35),Vector2(84,10),Vector2(-52,-40)]:
		var tree: Node3D = world.Landmark.place(root,Oak,world.ground(Plan.town+offset),offset.x*.22,1.14 if offset.x<-55.0 else .74)
		world.solid(tree,Vector3.UP*1.1,Vector3(.65,2.2,.65))
	var flowers: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 17183
	for offset: Vector2 in [Vector2(-47,11.6),Vector2(-55,22.1),Vector2(34.3,-13.4),Vector2(-62,32),Vector2(64,35),Vector2(53,19)]:
		var center := Plan.town+offset
		if Plan.paving_at(center)>.48:
			var planter: Node3D = world.Landmark.place(root,FlowerBed,world.ground(center),rng.randf_range(-.19,.19))
			world._finish_stone(planter)
			world.solid(planter,Vector3.UP*.23,Vector3(1.84,.46,.92))
			continue
		for _i in 32:
			var p := center+Vector2(rng.randf_range(-2.7,2.7),rng.randf_range(-1.5,1.5))
			if Plan.paving_at(p)>.22: continue
			var axis := Basis(Vector3.UP,rng.randf_range(0,TAU)).scaled(Vector3.ONE*rng.randf_range(.67,1.16))
			flowers.append(Transform3D(axis,world.ground(p)))
	world.Field.batch(root,world.Field.Model.FLOWERS,flowers,1,120)

func _people(world,root: Node3D) -> void:
	var rows := [
		["旅商绫川",Plan.town+Vector2(-33,22.6),"港城市集","每天清晨都有新货运进拱廊。沿着湖边的灯柱往东，可以到暮色湖港搭渡船。","mint_jacket"],
		["书吏伊诺",Plan.library_site("clerk"),"图书院天井","书龛里收着旧港的航海图和藏书。北面屋顶步道的石阶通向蓝顶钟亭，能望见港城和远山。","cream_knit"],
		["渡船人夏渡",Plan.shore+Vector2(-5,-2.8),"暮色湖港","木栈台尽头停着往湖心岛的渡船。走到岸边的候船点按 F 即可上船。","night_jacket"],
		["信使涟漪",Plan.town+Vector2(-3,2.8),"港城见闻","我想收集港城的故事。聊过三位街上的居民，记得按 L 在手记领取报酬。","cream_knit"],
		["猎手洛森",Plan.town+Vector2(53,6),"林间巡查","从风铃草原营地出发，往北就能遇见兽群。小心碧冠蝰，它出招后会后撤。","night_jacket"],
		["花商初晴",Plan.town+Vector2(-39,11.9),"街坊来信","沿街的房子都可以敲门。走近按 F 拜访四位不同的住户，再打开手记领取谢礼。","mint_jacket"],
	]
	for i in rows.size():
		var row: Array = rows[i]
		var profile := Profile.seeded_character("harbor-worker-%d" % i,{
			"name":row[0],"gender":"female" if i in [0,3,5] else "male","wardrobe":{"top":row[4],"pants":"cargo","shoes":"ink_shoes"}})
		var actor := MorphAvatar.spawn_in_world(root,profile,PI if i==0 else .18,1)
		actor.position = world.ground(row[1])+Vector3.UP*.022
		if i==1: actor.position.y = RooftopsLibrary.library_floor()+.022
		actor.animate(.1,0,true)
		staff.append(actor)
		speakers["harbor_staff_%d" % i]=[actor,str(row[0]),str(row[2]),str(row[3])]
		world._placard(root,row[0],actor.position+Vector3.UP*2.16,Color("ffecbe"),11.0)

func nearby(at: Vector3) -> String:
	for i in 2:
		var board := Plan.board(i)
		if at.distance_squared_to(Vector3(board.x,Plan.DECK_Y,board.y)) < 2.85*2.85:
			return "ferry_%d" % i
	for key: String in speakers:
		if at.distance_squared_to(speakers[key][0].global_position)<2.18*2.18: return key
	return ""

func prompt(key: String) -> String:
	if key=="ferry_0": return "F  乘船前往湖心岛"
	if key=="ferry_1": return "F  乘船前往暮色湖港"
	return "F  与%s交谈" % speakers[key][1] if speakers.has(key) else ""

func converse(game,key: String) -> bool:
	if not speakers.has(key): return false
	var entry: Array = speakers[key]
	var contacts: Dictionary=game.inventory.preference("town_contacts",{}).duplicate()
	if not contacts.has(key):
		contacts[key]=true
		if not game.inventory.set_preference("town_contacts",contacts): game._note("无法保存拜访记录")
	game._show("talk",entry[1]+" · "+entry[2],entry[3])
	return true

func step(delta: float,observer: Vector3) -> void:
	garden_workshops.step(delta,observer)
	inn_warehouse.step(delta,observer)
	_elapsed += delta
	if _elapsed<.08: return
	for actor: MorphAvatar in staff:
		if actor.global_position.distance_squared_to(observer)<42.0*42.0:
			actor.animate(_elapsed,0,true)
	_elapsed = 0.0

func _build_docks(world,root: Node3D) -> void:
	for rect: Rect2 in [Plan.port_pier,Plan.ISLAND_PIER]:
		_dock(world,root,rect)
	var office: Node3D = world.Landmark.place(root,Master,world.ground(Plan.shore+Vector2(-8.6,-7.0)),.02)
	world.solid(office,Vector3.UP*1.7,Vector3(8.0,3.45,7.0))
	world._finish_stone(office)
	world._place_lantern(Plan.shore+Vector2(-6.5,1.5))
	world._place_lantern(Plan.shore+Vector2(4.4,-2.72),false,Plan.DECK_Y)
	world._place_lantern(Plan.ISLAND_BOARD+Vector2(8,-2.68),false,Plan.DECK_Y)
	world.Landmark.place(root,Oak,world.ground(Plan.shore+Vector2(-5.3,6.0)),.23,.85)
	for at: Vector2 in [Plan.shore+Vector2(-1.45,-3.35),Plan.shore+Vector2(-10.3,-3.7)]:
		world.Landmark.place(root,GOODS,world.ground(at),.35,.70)
	var island_trail: Array = world.Geo.route_points(Plan.island_approach)
	world._path(island_trail,3.3,"请给岛上渡口留出步道",Color("b6a787"),.06)
	var fork: Vector3 = world.ground(Vector2(-142.4,180.0))
	world._placard(root,"湖心岛渡口",fork+Vector3.UP*2.1,Color("ffdfb0"),37.0)
	for i in 2:
		var p := Plan.board(i)
		var station := Vector3(p.x,Plan.DECK_Y,p.y)
		world._placard(root,Plan.PORT_NAME if i==0 else Plan.ISLAND_NAME,station+Vector3.UP*2.25,Color("ffdab2"),66.0)
		var end := Plan.channel[0] if i==0 else Plan.channel[-1]
		var hull: Node3D = Boat.instantiate()
		hull.position = Vector3(end.x,Plan.WATER_Y,end.y)
		hull.rotation.y = -PI*.5 if i==0 else PI*.5
		root.add_child(hull)
		moored.append(hull)

func _dock(world,root: Node3D,rect: Rect2) -> void:
	var base := Vector3(rect.position.x,Plan.DECK_Y,rect.position.y)
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index: Vector2 in [Vector2(0,0),Vector2(1,0),Vector2(0,1),Vector2(1,0),Vector2(1,1),Vector2(0,1)]:
		var p := index*rect.size
		mesh.set_uv(p)
		mesh.add_vertex(base+Vector3(p.x,.048,p.y))
	mesh.generate_normals()
	var skin := MeshInstance3D.new()
	skin.mesh = mesh.commit()
	skin.material_override = Kit._deck_paint(false)
	root.add_child(skin)
	var middle := rect.get_center()
	world.solid(root,Vector3(middle.x,Plan.DECK_Y-.13,middle.y),Vector3(rect.size.x,.26,rect.size.y))
	var rails: Array[Transform3D] = []
	for side: float in [rect.position.y+.14,rect.end.y-.14]:
		for i in 7:
			var x := rect.position.x+i*rect.size.x/7.0
			var next := x+rect.size.x/7.0
			if side>middle.y and absf((x+next)*.5-middle.x)<2.4: continue
			var a := Vector3(x,Plan.DECK_Y,side)
			var b := Vector3(next,Plan.DECK_Y,side)
			rails.append(Kit._module(a,b,3.0))
			world.solid(root,(a+b)*.5+Vector3.UP*.45,Vector3(next-x,.90,.16))
			var depth: float = Plan.DECK_Y-world.ground(Vector2(x,side)).y
			if depth>2.0 and i%2==0:
				world._timber(Vector3(x,Plan.DECK_Y-depth*.50-.12,side),Vector3(.28,depth,.29),Color("6e5344"))
	Kit._batch(world,root,Kit.TimberRail,"DockRailsWest" if middle.x<-500 else "DockRailsEast",rails,380.0)
