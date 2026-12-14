extends RefCounted
## The floor plan is shared with the Blender castle bake.

const PLAN := preload("res://games/princess/assets/villa_layout.json")
const Model := preload("res://games/princess/assets/lakeside_inner_court.glb")
const Oak := preload("res://games/princess/assets/lakeside_round_oak.glb")
const Field := preload("res://games/princess/estate_field.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Armory := preload("res://games/princess/estate_armory.gd")
const TITLES := ["餐厅", "铁匠铺", "水果店", "内庭公园"]
const VISIT_DETAILS := ["用餐恢复", "强化近战武器", "试吃苹果和柑橘", "喷泉与花园"]
const ACTIONS := ["court_dining", "court_smith", "court_fruit"]
const SHOP_PAGES := ["court_smith", "court_fruit"]
const PROMPTS := {
	"court_dining": "F  在餐厅用餐",
	"court_smith": "F  和铁匠交谈",
	"court_fruit": "F  查看今日水果",
}
const VISITORS := ["林岚", "柏恩", "苏荷"]
const OUTFITS := ["cream_knit", "night_jacket", "mint_jacket"]
const SERVICE := [Vector2(-13.6,-28.7),Vector2(13.6,-25.9),Vector2(13.6,-34.0)]
const PARK_ARRIVAL := Vector2(0,-24.3)
const COUNTERS := [Vector2(-15.35,-28.7),Vector2(15.35,-25.9),Vector2(15.35,-34.0)]
const COUNTER_SIZES := [Vector3(1.10,1.03,4.65),Vector3(1.10,1.03,3.5),Vector3(1.10,1.03,3.95)]
const BENCHES := [Vector2(4.65,-27.5),Vector2(-4.62,-35.6)]
const FORGE_SITE := Vector2(17.57,-23.43)

static var front: float = PLAN.data.keep_back
static var back: float = PLAN.data.district.back
static var half_width: float = PLAN.data.keep_width * .5
static var garden_half: float = PLAN.data.district.garden_half
static var divider: float = PLAN.data.district.shop_divider
static var height: float = PLAN.data.district.wall_height
static var floor_area := Rect2(-half_width,back,2.0*half_width,front-back)
static var rooms := [
	Rect2(-half_width,back,half_width-garden_half,front-back),
	Rect2(garden_half,divider,half_width-garden_half,front-divider),
	Rect2(garden_half,back,half_width-garden_half,divider-back),
	Rect2(-garden_half,back,2.0*garden_half,front-back),
]

var staff: Array[MorphAvatar] = []
var _idle_time := 0.0

static func room_at(local: Vector2) -> String:
	for i in rooms.size():
		if rooms[i].has_point(local): return TITLES[i]
	return ""

static func map_arrival(index: int) -> Vector2:
	return SERVICE[index] if index < SERVICE.size() else PARK_ARRIVAL

static func nearest_service(local: Vector2) -> String:
	var label := room_at(local)
	var index := TITLES.find(label)
	if index < 0 or index >= SERVICE.size(): return ""
	return ACTIONS[index] if local.distance_squared_to(SERVICE[index]) < 2.20*2.20 else ""

static func placement_error(local: Vector2, radius: float) -> String:
	if absf(local.y-front) < radius+.85 and absf(local.x)<radius+2.7:
		return "请给通往内庭的拱门留出空间"
	if not floor_area.grow(radius+.13).has_point(local): return ""
	if not floor_area.grow(-radius-.33).has_point(local) or absf(absf(local.x)-garden_half) < radius+.52:
		return "请给内庭石墙和拱门留出空间"
	if absf(local.x) < radius+2.4 or (local.x > garden_half and absf(local.y-divider)<radius+.25):
		return "请给内庭散步道留出空间"
	for i in COUNTERS.size():
		var dims: Vector3 = COUNTER_SIZES[i]
		var size := Vector2(dims.x,dims.z)
		if Rect2(COUNTERS[i]-size*.5,size).grow(radius+.58).has_point(local) or local.distance_to(SERVICE[i]) < radius+1.0:
			return "请给店铺柜台留出空间"
	for raw: Array in PLAN.data.district.tables+PLAN.data.district.planters:
		if local.distance_to(Vector2(raw[0],raw[1])) < radius+1.46: return "请给餐桌与花坛留出空间"
	for lawn: Array in PLAN.data.district.lawns:
		var position := Vector2(lawn[0],lawn[1])
		var extent := Vector2(lawn[2],lawn[3])+Vector2.ONE*radius
		if ((local-position)/extent).length_squared()<1.0: return "请给花园草坪留出空间"
	for bench: Vector2 in BENCHES:
		if local.distance_to(bench)<radius+1.22: return "请给公园座椅留出空间"
	if local.distance_to(FORGE_SITE)<radius+1.3: return "请给炉台留出空间"
	return ""

static func _lawns(world, parent: Node3D) -> void:
	# The court is rotated with the castle. Its baked lawn tops are 13.2 cm
	# above the floor in local space, independent of the lake terrain below.
	if "stream" in world and world.stream!=null:
		parent.set_meta(Field.COVER,world.stream.cover)
	var grass: Array[Transform3D] = []
	var flowers: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 2105
	for lawn: Array in PLAN.data.district.lawns:
		var center := Vector2(lawn[0],lawn[1])
		# Leave the limestone border clear even when the wind bends the tips.
		var radii := Vector2(lawn[2],lawn[3])-Vector2.ONE*.44
		for i in 216:
			var angle := i*2.39996+rng.randf_range(-.12,.12)
			var p := center+Vector2.from_angle(angle)*radii*sqrt((i+rng.randf())/216.0)
			var root := Vector3(p.x,.132,p.y)
			var basis := Basis(Vector3.UP,rng.randf_range(0.0,TAU))
			grass.append(Transform3D(basis.scaled(Vector3.ONE*rng.randf_range(.56,.86)),root))
			if i%36==5:
				flowers.append(Transform3D(basis.scaled(Vector3.ONE*rng.randf_range(.84,1.10)),root))
	Field.batch(parent,Field.Model.GRASS,grass,1,48.0)
	Field.batch(parent,Field.Model.FLOWERS,flowers,0,48.0)

var clock
var signs: Array[Label3D] = []
const MARKET := {
	"wood":2, "grain":3, "egg":5, "bread":9, "pie":22, "stone":1, "iron_ore":6
}
const GOODS := {"seed":2,"hen":12,"fruit":4,"grain":5,"coal":6,"sapling":7}

static func duty(index: int,hour: float) -> String:
	var start: float = [6.,8.,7.][index]
	var close: float = [22.,19.,21.][index]
	if hour<start-1 or hour>=close: return "休息"
	if hour<start: return "备货"
	if hour>=12.+index*.5 and hour<12.5+index*.5: return "午休"
	return "营业"

func build(world, parent: Node3D) -> void:
	clock = world.clock
	var art := world.Landmark.place(parent,Model,Vector3.ZERO) as Node3D
	art.name = "CastleInnerCourt"
	world._finish_stone(art)
	_lawns(world,parent)
	_box(world,parent,floor_area,-.26,.26)
	_box(world,parent,Rect2(-half_width,back-.22,2.0*half_width,.44),0,height)
	for side: float in [-1.0,1.0]:
		_box(world,parent,Rect2(side*half_width-.22,back,.44,front-back),0,height)
	var half_portal := float(PLAN.data.district.door_width)*.5
	var cuts: Array = PLAN.data.district.doorways
	_partition(world,parent,-garden_half,back,front,[cuts[0]],half_portal)
	_partition(world,parent,garden_half,back,front,[cuts[2],cuts[1]],half_portal)
	_box(world,parent,Rect2(garden_half,divider-.16,half_width-garden_half,.32),0,height)
	for index in 3:
		_box(world,parent,rooms[index],height-.23,.24)
		var spot: Vector2 = COUNTERS[index]
		var size: Vector3 = COUNTER_SIZES[index]
		world.solid(parent, Vector3(spot.x,size.y*.5,spot.y),size)
		var title: String = TITLES[index]
		var side := signf(spot.x)
		world._placard(parent,title,Vector3(side*(garden_half-1.12),3.43,cuts[index]),Color("ffe5ae"),18)
		world._lamp(Vector3(spot.x-side*2.4,3.1,spot.y),Color("ffd6a1"),1.32,11.5)
		var profile := Profile.seeded_character("island-court-"+ACTIONS[index],{
			"name":VISITORS[index],"gender":"male" if index == 1 else "female","body_height":52.0+(index%2)*12.0,
			"wardrobe":{"top":OUTFITS[index],"pants":"cargo" if index == 1 else "denim","shoes":"ink_shoes"},
		})
		var person := MorphAvatar.spawn_in_world(parent,profile,-side*PI*.5,1)
		person.name = "CastleStaff%d" % index
		person.position = Vector3(spot.x+side*1.27,.025,spot.y)
		person.animate(.1,0,true)
		staff.append(person)
		signs.append(world._placard(parent,VISITORS[index],person.position+Vector3.UP*2.25,Color("fff2d4"),10))
	for raw: Array in PLAN.data.district.tables:
		world.solid(parent,Vector3(raw[0],.425,raw[1]),Vector3(2.38,.85,1.27))
		for side: float in [-1.0,1.0]:
			world.solid(parent,Vector3(raw[0],.26,raw[1]+side*.89),Vector3(1.55,.52,.35))
	for raw: Array in PLAN.data.district.planters:
		world.solid(parent,Vector3(raw[0],.30,raw[1]),Vector3(2.22,.60,2.22))
		world.Landmark.place(parent,Oak,Vector3(raw[0],.56,raw[1]),raw[0]*.33,.44)
	for bench: Vector2 in BENCHES:
		world.solid(parent,Vector3(bench.x,.43,bench.y),Vector3(1.00,.86,2.15))
	world.solid(parent,Vector3(FORGE_SITE.x,1.12,FORGE_SITE.y),Vector3(2.1,2.24,2.13))
	var pool: Array = PLAN.data.district.fountain
	var base := StaticBody3D.new()
	base.position = Vector3(pool[0],.37,pool[1])
	var rim := CylinderShape3D.new()
	rim.radius = 1.83
	rim.height = .74
	var shape := CollisionShape3D.new()
	shape.shape = rim
	base.add_child(shape)
	parent.add_child(base)
	world._placard(parent,"餐厅  ←       内庭公园  ↑       铁匠铺 · 水果店  →",
		Vector3(0,3.55,front+.65),Color("f9e7b9"),16)
	world._placard(parent,"内庭公园",Vector3(0,3.13,front-.55),Color("f9e7b9"),18)
	world._lamp(Vector3(FORGE_SITE.x-1.05,1.65,FORGE_SITE.y-.99),Color("ff9b49"),.87,5.0)
	for at: Vector2 in [Vector2(-3.9,front-1.1),Vector2(3.55,back+2.0)]:
		var post: Vector3 = world.castle_point(Vector3(at.x,0,at.y))
		world._place_lantern(Vector2(post.x,post.z),false,post.y)

func step(delta: float, observer: Vector3) -> void:
	_idle_time += delta
	if _idle_time < .08: return
	var hour: float = clock.hours()
	for i in staff.size():
		var actor = staff[i]
		var status := duty(i,hour)
		actor.visible = status!="休息"
		signs[i].text = VISITORS[i]+" · "+status
		if actor.global_position.distance_squared_to(observer) < 28.0*28.0 and actor.visible:
			var dz := 1.4 if status in ["午休","备货"] else .52*sin(hour*PI)
			var offset: float = COUNTERS[i].y+dz-actor.position.z
			actor.position.z = move_toward(actor.position.z,COUNTERS[i].y+dz,_idle_time*.72)
			var walking := absf(offset)>.08
			actor.rotation.y = (0. if offset>0 else PI) if walking else -signf(COUNTERS[i].x)*PI*.5
			actor.animate(_idle_time,.72 if walking else 0.,true)
			signs[i].position.z = actor.position.z
	_idle_time = 0.0

static func interact(game, action: String) -> bool:
	match action:
		"court_dining":
			game._refill()
			var open := duty(0,game.estate.clock.hours())=="营业"
			game._show("talk","林岚 · 餐厅" if open else "餐厅 · 自助餐台","香草炖菜和烤面包刚出炉。用餐后，气血和耐力已补满。")
		"court_smith", "court_fruit":
			game._show(action)
		_:
			return false
	return true

static func guide(game) -> void:
	var ui = game.hud
	ui._page_title.text = "城堡导览"
	ui._page_body.add_child(ui._paragraph("四处场所都在一楼内庭。选择场所可在舆图标记位置。",15))
	for i in TITLES.size():
		var visit: Button = ui._shortcut("%s · %s" % [TITLES[i],VISIT_DETAILS[i]],"","map",_mark_visit.bind(game,i))
		ui._page_body.add_child(visit)

static func _mark_visit(game, index: int) -> void:
	var local := map_arrival(index)
	var point: Vector3 = game.estate.castle_point(Vector3(local.x,0,local.y))
	game.hud._waypoints[1] = Vector2(point.x,point.z)
	game._show("")
	game._note("已标记一楼 · " + TITLES[index])

static func panel(game, page: String) -> void:
	var ui = game.hud
	if page == "court_fruit":
		ui._page_title.text = "苏荷 · 水果店"
		ui._page_body.add_child(ui._shortcut("试吃苹果 · 恢复 25 气血","","",_taste.bind(game,false)))
		ui._page_body.add_child(ui._shortcut("试吃柑橘 · 恢复 35 耐力","","",_taste.bind(game,true)))
		_market(game)
		return
	ui._page_title.text = "柏恩 · 铁匠铺" if duty(1,game.estate.clock.hours())=="营业" else "铁匠铺 · 自助工台"
	ui._page_body.add_child(ui._paragraph("当前练习点数  %d" % game.armory.credits(),16))
	for blade: String in Armory.MELEE:
		var rank: int = game.armory.level(blade)
		var status := "已满级" if rank >= Armory.MAX_LEVEL else "强化消耗 %d 点" % (rank*2)
		var button: Button = ui._shortcut("%s  Lv.%d  ·  %s" % [Armory.title(blade),rank,status],"","",_forge.bind(game,blade))
		button.disabled = rank >= Armory.MAX_LEVEL or game.armory.credits() < rank*2
		ui._page_body.add_child(button)

static func _market(game) -> void:
	var ui = game.hud
	var bag = game.sandbox.craft
	var status := duty(2,game.estate.clock.hours())
	ui._page_title.text = "苏荷 · %s　港币 %d" % [status,bag.count("coin")]
	if status!="营业":
		ui._page_body.add_child(ui._paragraph("集市 07–21 时营业，13 时起午休半小时。柜台试吃全天开放。",15))
		return
	for buying in [false,true]:
		var list: Dictionary = GOODS if buying else MARKET
		for id: String in list:
			var label := "%s %s  ·  %d 港币　持有 %d" % ["购买" if buying else "出售",bag.NAMES[id],list[id],bag.count(id)]
			var button: Button = ui._shortcut(label,"","",_trade.bind(game,id,buying))
			button.disabled = bag.count("coin")<list[id] if buying else bag.count(id)==0
			ui._page_body.add_child(button)

static func _trade(game,id: String,buying: bool) -> void:
	if game._page!="court_fruit" or game._near()!="court_fruit": return
	var list: Dictionary = GOODS if buying else MARKET
	if not list.has(id): return
	if duty(2,game.estate.clock.hours())=="营业":
		var amount := 1 if buying else -1
		if game.sandbox.craft.apply({id:amount,"coin":-amount*int(list[id])}):
			game.sandbox.refresh()
	game._show("court_fruit")

static func _taste(game, citrus: bool) -> void:
	if game._page != "court_fruit" or game._near() != "court_fruit": return
	if citrus: game.combat.endurance = minf(100.0,game.combat.endurance+35.0)
	else: game.health = mini(100,game.health+25)
	game._show("")
	game._note("柑橘恢复了耐力" if citrus else "苹果恢复了气血")

static func _forge(game, blade: String) -> void:
	if game._page != "court_smith" or game._near() != "court_smith" or blade not in Armory.MELEE: return
	var changed: bool = game.armory.upgrade(blade)
	game._show("court_smith")
	game._note("%s强化到 Lv.%d" % [Armory.title(blade),game.armory.level(blade)] if changed else "强化未完成，请检查练习点数")

static func _partition(world, root: Node3D, x: float, start: float, end: float, cuts: Array, width: float) -> void:
	var edge := start
	for cut: float in cuts:
		_box(world,root,Rect2(x-.16,edge,.32,cut-width-edge),0,height)
		_box(world,root,Rect2(x-.16,cut-width,.32,width*2),3.08,height-3.08)
		edge = cut+width
	_box(world,root,Rect2(x-.16,edge,.32,end-edge),0,height)

static func _box(world, root: Node3D, rect: Rect2, base: float, tall: float) -> void:
	var center := rect.get_center()
	world.solid(root,Vector3(center.x,base+tall*.5,center.y),Vector3(rect.size.x,tall,rect.size.y))
