extends Node3D

const Way := preload("res://games/cultivation/cultivation_huawu.gd")
const Atlas := preload("res://games/cultivation/cultivation_frontier.gd")
const Road := preload("res://games/cultivation/cultivation_road_view.gd")
const Ferry := preload("res://games/cultivation/cultivation_ferry_view.gd")
const Primer := preload("res://games/cultivation/cultivation_rite_primer.gd")
const Lamp := preload("res://games/cultivation/assets/models/yunling_stone_lamp.glb")
const Marker := preload("res://scripts/landmark.gd")
const FONT := preload("res://assets/ui_font.ttc")
var wood := Road._material(Color("73553c"))
var plank := Road._material(Color("b78e61"))
var iron := Road._material(Color("50616a"))
var brass := Road._material(Color("c19e60"))
var light := Road._material(Color("ffca79"),true)
var flash: Node3D
var rain: CPUParticles3D
var age := 0.0

static func create(root: Node3D, p: Vector2, id: String):
	var site = new()
	site.name = id
	root.add_child(site)
	site.global_position = Vector3(p.x,Atlas.height(p),p.y)
	site.set_process(false)
	return site

static func place(view, root: Node3D, start: Vector2, region: Dictionary) -> void:
	var rect := Rect2(start,Atlas.CHUNK)
	var marks := {}
	match str(region.id):
		Way.VILLAGE:
			marks = {"Notice":Way.NOTICE,"BrokenBridge":Way.CROSSING,"Ford":Way.FORD,"Cart":Way.CART}
			for i in Way.FLOWERS.size():
				marks["flower"+str(i)] = Way.FLOWERS[i]
			for i in 4:
				marks["Pennant"+str(i)] = Way.WEST.lerp(Way.FORD+Vector2(-8,0),i/4.0)
		Way.MOUNTAIN_CITY:
			marks = {"Anvil":Way.ANVIL,"ore":Way.ORE}
		Way.WATER_TOWN:
			marks = {"DockA":Way.DOCK_A,"DockB":Way.DOCK_B,"RainBank":Way.LAKE}
	if region.id in [Way.VILLAGE,Way.CAVE,Way.CITY]:
		var center: Vector2=region.point
		for side: int in [-1,1]:
			var point:=center+Vector2(side*111,Atlas.road_curve(side*111,Atlas.CELL.x)+3)
			marks["SignWest" if side<0 else "SignEast"]=point
	if int(region.kind) in [2,3]:
		marks["GatePrimer"] = region.point + Vector2(5.5,3)
	if int(region.kind)==3 and int(region.level)>=3:
		for edge: Vector2 in [Vector2(144,0),Vector2(-144,0),Vector2(0,194),Vector2(0,-194),Vector2(11,12)]:
			marks["Storm"+str(marks.size())] = region.point + edge
	for id: String in marks:
		var p: Vector2 = marks[id]
		if not rect.has_point(p):
			continue
		var node = create(root,p,id)
		node._make(id,view,region)

func _make(id: String, view, region: Dictionary) -> void:
	match id:
		"BrokenBridge":
			global_position.y = 8.10
			view.bridge_node = self
			rebuild_bridge(view.bridge_open)
		"Cart":
			_timber_cart(self)
			rotation.z = 0.14
			_sign("翻倒的运木车",2.3)
		"Ford":
			_sign("青石浅滩　木车辙向东",1.6)
			for i in 6:
				Road._round(self,Vector3(i*1.8-4.5,0.04,0),Vector3(1.45,.18,.94),iron)
		"Notice":
			Ferry._sign(self,"花溪桥 · 招工",Vector3.ZERO,wood,brass)
			for side: float in [-1,1]:
				Marker.place(self,Lamp,Vector3(side*1.8,0,0))
		"SignWest","SignEast":
			Ferry._sign(self,"西 · 花坞　　松烟秘窟　　东 · 星渡",Vector3.ZERO,wood,brass)
		"Anvil":
			Road._block(self,Vector3(0,.4,0),Vector3(1,.8,.9),wood)
			Road._block(self,Vector3(0,.93,0),Vector3(1.4,.28,.65),iron)
			Ferry._sign(self,"青纹炉 · 矿在东南坡",Vector3(1.6,0,0),wood,brass)
		"DockA","DockB":
			Marker.place(self,Lamp,Vector3.RIGHT)
			Ferry._sign(self,"雨歇夜渡",Vector3(-1.1,0,0),wood,brass)
			var sign_z := -1 if id=="DockA" else 1
			var pier := Node3D.new()
			add_child(pier)
			var here:=Vector2(global_position.x,global_position.z)
			var afloat:=here+Vector2(0,sign_z*10)
			pier.global_position=Vector3(afloat.x,-2.1,afloat.y)
			Ferry._build_boat(pier,wood,plank,brass,light)
			view.night_boats[id]=pier
			for i in 6:
				Road._block(self,Vector3(0,.07,sign_z*i*.40),Vector3(2.2,.14,.39),plank)
		"RainBank":
			global_position.y = -2.1
			view.rain_bank = self
			_build_rain()
		"GatePrimer":
			var demo := Primer.new()
			add_child(demo)
			demo.setup(region.skin,Way.extra_rite(region.skin) if int(region.kind)==3 else "")
		_:
			if id.begins_with("Storm"):
				_storm()
			elif id.begins_with("Pennant"):
				Road._rod(self,Vector3.ZERO,Vector3.UP*2.2,.065,wood)
				Road._block(self,Vector3(.34,1.85,0),Vector3(.65,.36,.04),Road._material(Color("f1dfb1")))
			else:
				view.register_gatherable(id,self)
				if id=="ore":
					for i in 5:
						Road._round(self,Vector3(sin(i)*.55,.36,cos(i)*.52),Vector3(.63,.84,.61),iron)
					_sign("青纹铁脉",1.55)
				else:
					for i in 6:
						var pos := Vector3(sin(i)*.33,.62+i*.036,cos(i)*.30)
						Road._rod(self,Vector3.ZERO,pos,.032,wood)
						Road._round(self,pos,Vector3(.23,.27,.22),Road._material(Color("d87591")))
					_sign("绯蓼花",1.15)

func _sign(words: String, h: float) -> void:
	var label := Label3D.new()
	label.font = FONT
	label.text = words
	label.position.y = h
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = .0045
	label.visibility_range_end = 30
	add_child(label)

func _timber_cart(parent: Node3D) -> void:
	Road._build_cart(parent,wood,plank,iron,brass,light,false)
	for i in 3:
		Road._rod(parent,Vector3((i-1)*.3,1.08,-1.15),Vector3((i-1)*.3,1.08,1.3),.13,plank)

func rebuild_bridge(open: bool) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	for i in range(-22,23):
		if not open and absi(i)<12:
			continue
		Road._block(self,Vector3(i,-.15,0),Vector3(.99,.30,4),plank if i%3 else wood)
		if i%4==0:
			for side: float in [-1,1]:
				Road._rod(self,Vector3(i,-.45,side*1.88),Vector3(i,.95,side*1.88),.10,wood)
	for x: float in [-17,-7,7,17]:
		var bed:=Atlas.height(Way.CROSSING+Vector2(x,0))-global_position.y
		if bed > -.65:
			continue
		for side: float in [-1,1]:
			var z:=side*1.55
			var cap: float = -.32 if open or absf(x)>12 else maxf(bed+.4,-2.8)
			Road._block(self, Vector3(x,bed+.15,z),Vector3(.99,.5,.98),iron)
			Road._rod(self,Vector3(x,bed+.35,z),Vector3(x,cap,z),.26,wood)
			if open and absf(x)==7:
				Road._rod(self,Vector3(x,cap-2.1,z),Vector3(x+3.7,cap,z),.14,wood)
				Road._rod(self,Vector3(x,cap-2.1,z),Vector3(x-3.7,cap,z),.14,wood)
		if open:
			Road._block(self,Vector3(x,-.35,0),Vector3(.52,.48,4.18),wood)
	var spans := [Vector2(-22.5,22.5)] if open else [Vector2(-22.5,-11.5),Vector2(11.5,22.5)]
	for span: Vector2 in spans:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(span.y-span.x,.34,4)
		shape.shape = box
		body.position = Vector3((span.x+span.y)*.5,-.17,0)
		body.add_child(shape)
		add_child(body)
		for side: float in [-1,1]:
			Road._rod(self,Vector3(span.x,.78,side*1.88),Vector3(span.y,.78,side*1.88),.06,wood)
	for side: float in [-1,1]:
		Marker.place(self,Lamp,Vector3(side*20.0,0,2.3))
		_approach(side)
func _approach(side: float) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var previous := PackedVector3Array()
	for i in 9:
		var x:=side*lerpf(22.5,34,i/8.0)
		var edge:=PackedVector3Array()
		for z: float in [-2,2]:
			var point:=Way.CROSSING+Vector2(x,z)
			var h:=Way.deck_height(point,Atlas.height(point),INF,true)
			edge.append(Vector3(x,h-global_position.y+.012,z))
		if not previous.is_empty():
			var face: Array[Vector3]=[previous[0],edge[0],previous[1],edge[0],edge[1],previous[1]]
			if side<0: face.reverse()
			for v in face: surface.add_vertex(v)
		previous=edge
	surface.generate_normals()
	var ramp:=MeshInstance3D.new()
	ramp.mesh=surface.commit()
	ramp.material_override=plank
	add_child(ramp)
	ramp.create_trimesh_collision()

func _storm() -> void:
	var charred := Road._material(Color("382f31"))
	Road._rod(self,Vector3.ZERO,Vector3(.3,4.9,0),.23,charred)
	Road._rod(self,Vector3(.12,2.1,0),Vector3(-1.7,3.4,.3),.10,charred)
	Road._block(self,Vector3(1.5,.25,0),Vector3(.6,.50,.68),iron).rotation.z=.28
	Road._block(self,Vector3(2,.31,.4),Vector3(.48,.28,.45),plank).rotation.z=-.45
	flash=Node3D.new()
	add_child(flash)
	var pts := [Vector3(-.4,10,.2),Vector3(.5,6.1,.25),Vector3(-.25,6.5,-.1),Vector3(.2,3.1,.04),Vector3.ZERO]
	for i in range(1,pts.size()):
		Road._rod(flash,pts[i-1],pts[i],.075,light)
	age=fposmod(global_position.x*.27,4)
	set_process(true)

func _build_rain() -> void:
	rain = CPUParticles3D.new()
	rain.amount = 160
	rain.lifetime = 1.1
	rain.local_coords = true
	rain.position.y=11
	rain.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents=Vector3(17,1,26)
	rain.direction=Vector3(-.15,-1,0)
	rain.spread=3
	rain.initial_velocity_min=13
	rain.initial_velocity_max=16
	var drop := BoxMesh.new()
	drop.size=Vector3(.025,.48,.025)
	drop.material=Road._material(Color("a9c9d5"),true)
	rain.mesh=drop
	add_child(rain)

func _process(delta: float) -> void:
	age+=delta
	if is_instance_valid(flash):
		flash.visible=fmod(age,4.3)<.20
