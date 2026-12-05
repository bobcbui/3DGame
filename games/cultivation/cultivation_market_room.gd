extends Node3D

const Road := preload("res://games/cultivation/cultivation_road_view.gd")
const Streets := preload("res://games/cultivation/cultivation_market_streets.gd")
const Roof := preload("res://games/cultivation/assets/houses/market_roof.glb")
const Landmark := preload("res://scripts/landmark.gd")
const FONT := preload("res://assets/ui_font.ttc")
const Avatar := preload("res://scripts/rigged_avatar.gd")
const Profile := preload("res://scripts/character_profile.gd")
static var paint := {}
var shutters: Array[Node3D] = []
var drying_rack: Node3D
var balcony_gate_shape: CollisionShape3D
var balcony_gate: MeshInstance3D
var stock: Node3D
var opened := false
var window_tween: Tween
var solid := StaticBody3D.new()

static func build(parent: Node3D, spec: Dictionary, origin: Vector2, preview := false):
	var room = new()
	room.name = "Market_"+str(spec.use)
	var p: Vector2 = spec.point
	room.position = Vector3(p.x-origin.x,Streets.Atlas.height(p),p.y-origin.y)
	room.rotation.y = spec.yaw
	parent.add_child(room)
	room._build(spec,preview)
	return room

static func material(tint: String) -> StandardMaterial3D:
	if not paint.has(tint): paint[tint] = Road._material(Color(tint))
	return paint[tint]

func block(at: Vector3, size: Vector3, tint: String, collision := false) -> MeshInstance3D:
	var mesh := Road._block(self,at,size,material(tint))
	if collision:
		var shape := BoxShape3D.new()
		shape.size = size
		_add_shape(shape,at)
	return mesh

func _add_shape(shape: Shape3D, at: Vector3) -> void:
	var node := CollisionShape3D.new()
	node.shape = shape
	node.position = at
	solid.add_child(node)

func _build(spec: Dictionary, preview: bool) -> void:
	add_child(solid)
	var inn: bool = spec.use=="inn"
	var height := 6.75 if inn else 3.85
	var plaster := "edd6ae" if spec.use!="dye" else "efd3c7"
	block(Vector3(0,-.48,0),Vector3(11.1,1.12,8.1),"a3937f",true)
	block(Vector3(0,1.77,-3.95),Vector3(11,3.55,.18),plaster,true)
	for side: float in [-1,1]:
		block(Vector3(side*5.40,1.78,0),Vector3(.19,3.55,8),plaster,true)
		block(Vector3(side*3.43,1.69 if inn else 1.79,3.92),Vector3(4.06,3.39 if inn else 3.56,.19),plaster,true)
		_casement(side*3.49,3.0 if inn else 2.0,4.04)
		for x: float in [1.46,5.38]:
			block(Vector3(side*x,1.68 if inn else 1.80,4.04),Vector3(.20,3.38 if inn else 3.68,.27),"785044",true)
		_lamp(Vector3(side*1.89,2.94,4.20))
		for z: float in [-3.80,0,3.80]:
			block(Vector3(side*5.52,1.83,z),Vector3(.20,3.65,.18),"825949")
		for h: float in [.31,3.43]:
			block(Vector3(side*5.55,h,0),Vector3(.22,.15,8.03),"95674f")
		for z: float in [-1.85,1.85]:
			block(Vector3(side*5.53,1.95,z),Vector3(.16,1.28,1.66),"805446")
			block(Vector3(side*5.63,1.95,z),Vector3(.06,1.08,1.47),"dcbd86")
			for bar in 4:
				block(Vector3(side*5.68,1.95,z+(bar-1.5)*.37),Vector3(.055,1.09,.045),"815944")
			block(Vector3(side*5.68,2.26,z),Vector3(.06,.055,1.50),"815944")
			block(Vector3(side*5.63,1.29,z),Vector3(.35,.11,1.87),"a37a5c")
	for x: float in [-5.28,-2.72,0,2.72,5.28]:
		block(Vector3(x,1.82,-4.01),Vector3(.18,3.62,.22),"8d644f")
	block(Vector3(0,3.29 if inn else 3.50,4.04),Vector3(11.3,.26,.33),"845245",true)
	block(Vector3(0,3.22,4.18),Vector3(2.55,.49,.13),"325e61")
	_letters(spec.title,Vector3(0,3.23,4.27),.006)
	var roof := Landmark.place(self,Roof,Vector3.UP*height)
	for mesh: MeshInstance3D in roof.find_children("*","MeshInstance3D",true,false):
		for surface in mesh.mesh.get_surface_count():
			var pigment:=mesh.mesh.surface_get_material(surface) as StandardMaterial3D
			if pigment: pigment.vertex_color_use_as_albedo=true
	block(Vector3(0,height-.08,0),Vector3(11.55,.19,8.45),"946a51",true)
	match spec.use:
		"inn": _inn()
		"ledger":
			block(Vector3(-2.2,.61,-.55),Vector3(3.55,1.08,1.07),"935e47",true)
			for i in 3:
				block(Vector3(-1.6+i*.26,1.18,-.50),Vector3(.38,.035,.53),"f5dda6").rotation.y=i*.15
			for i in 4:
				block(Vector3(-3.8+i*.43,2.07,4.18),Vector3(.32,1.12-.14*i,.14),["a77653","b68f64","775447","ceac79"][i])
			_shed()
			if not preview:
				Avatar.spawn_in_world(self,Profile.seeded_character("xingdu_timber",{"name":"木行掌柜"})).position=Vector3(-2.15,.08,-1.73)
		"dye":
			drying_rack=Node3D.new()
			add_child(drying_rack)
			for i in 3:
				var x := -3.55+i*.72
				Road._block(drying_rack,Vector3(x,2.18,4.25),Vector3(.57,2.85-.21*i,.065),material(["b75670","d48798","a46e96"][i]))
				Road._block(drying_rack,Vector3(x,1.06+.105*i,4.29),Vector3(.57,.11,.035),material("edc98a"))
			for i in 2:
				Road._drum(self,Vector3(2.82+i*1.34,.56,.1),.65,.54,.95,material("825c48"),14)
				Road._drum(self,Vector3(2.82+i*1.34,1.04,.1),.61,.58,.05,material("ad566e" if i==0 else "916687"),14)
			if not preview:
				Avatar.spawn_in_world(drying_rack,Profile.seeded_character("huawu_dyer",{"name":"绯蓼染娘"})).position=Vector3(-2.9,.08,-1.7)

func _casement(x: float,y: float,z: float) -> void:
	block(Vector3(x,y,z),Vector3(1.69,1.0,.09),"996549")
	block(Vector3(x,y,z+.055),Vector3(1.48,.80,.04),"ecd293")
	for i in 5:
		block(Vector3(x+(i-2)*.30,y,z+.092),Vector3(.04,.85,.04),"785147")
	block(Vector3(x,y,z+.095),Vector3(1.48,.055,.04),"785147")

func _lamp(at: Vector3) -> void:
	Road._rod(self,at+Vector3.UP*.35,at+Vector3.UP*.53,.032,material("795641"))
	Road._drum(self,at,.20,.22,.49,material("eebd71"),10)
	for y: float in [-.26,.25]:
		block(at+Vector3.UP*y,Vector3(.46,.061,.45),"97624a")

func _letters(words: String,at: Vector3,unit: float) -> void:
	var label := Label3D.new()
	label.font=FONT
	label.font_size=52
	label.pixel_size=unit
	label.text=words
	label.position=at
	label.modulate=Color("ffdf99")
	label.outline_size=2
	add_child(label)

func _shed() -> void:
	# Local -X is the unloading side of the south-facing ledger office.
	for x: float in [-6.9,-5.7]:
		for z: float in [-2.8,1.6]:
			block(Vector3(x,1.32,z),Vector3(.14,2.65,.14),"895f45",true)
	block(Vector3(-6.36,2.73,-.6),Vector3(2.12,.16,5.26),"738385",true)
	stock=Node3D.new()
	stock.name="DeliveredTimber"
	add_child(stock)
	for i in 9:
		var x := -6.52+(i%3)*.32
		var y := .22+floori(i/3.0)*.28
		Road._rod(stock,Vector3(x,y,-2.40),Vector3(x,y,.97),.18,material("ac8058"))
	stock.hide()

func _inn() -> void:
	var deck := 3.43
	block(Vector3(0,deck-.10,1.07),Vector3(10.8,.20,5.84),"ae8261",true)
	block(Vector3(4.24,deck-.10,-2.9),Vector3(2.35,.20,2.3),"ae8261")
	for i in 18:
		var h := (i+1)*(deck-.08)/18.0+.08
		block(Vector3(-4.38+(i+.5)*.42,h*.5,-2.86),Vector3(.43,h,1.97),"b68a63")
	# One continuous walk surface has no vertical lip where the stair meets the landing.
	var ramp := ConcavePolygonShape3D.new()
	var faces := PackedVector3Array()
	var left := Vector3(-4.52,.075,-3.95)
	for edge: Vector3 in [Vector3(3.12,deck,-3.95),Vector3(5.40,deck,-3.95)]:
		var across := Vector3(0,0,2.16)
		faces.append_array(PackedVector3Array([left,edge,left+across,left+across,edge,edge+across]))
		left=edge
	ramp.set_faces(faces)
	_add_shape(ramp,Vector3.ZERO)
	block(Vector3(0,5.0,-3.95),Vector3(11,3.20,.18),"eddbbb",true)
	block(Vector3(-5.4,5.0,0),Vector3(.19,3.20,8),"eddbbb",true)
	block(Vector3(5.4,deck+.43,0),Vector3(.2,.86,8),"b28a6c",true)
	for interval: Vector2 in [Vector2(-4,-.15),Vector2(3.05,4)]:
		block(Vector3(5.4,5.35,(interval.x+interval.y)*.5),Vector3(.19,2.05,interval.y-interval.x),"eddbbb",true)
	for z: float in [-.15,3.05]:
		var leaf := Node3D.new()
		leaf.position=Vector3(5.43,5.37,z)
		add_child(leaf)
		var pivot_sign := 1 if z<0 else -1
		Road._block(leaf,Vector3(0,0,pivot_sign*.8),Vector3(.13,2,1.58),material("976849"))
		var shutter_body := AnimatableBody3D.new()
		shutter_body.sync_to_physics=false
		leaf.add_child(shutter_body)
		var panel:=CollisionShape3D.new()
		var box:=BoxShape3D.new()
		box.size=Vector3(.13,2,1.58)
		panel.shape=box
		panel.position.z=pivot_sign*.8
		shutter_body.add_child(panel)
		for y: float in [-.68,.68]:
			Road._block(leaf,Vector3(-.08,y,pivot_sign*.8),Vector3(.07,.13,1.62),material("c39d72"))
		shutters.append(leaf)
	block(Vector3(-2.75,4.03,3.94),Vector3(5.5,1.20,.20),"9a6953",true)
	block(Vector3(4.05,4.03,3.94),Vector3(2.9,1.20,.20),"9a6953",true)
	balcony_gate=block(Vector3(1.30,4.03,3.94),Vector3(2.60,1.20,.20),"9a6953",true)
	balcony_gate_shape=solid.get_child(-1)
	for x: float in [-5.34,-2.7,0,2.7,5.34]:
		block(Vector3(x,5.10,3.94),Vector3(.18,3.2,.23),"875b46",true)
	for side: float in [-1,1]:
		block(Vector3(side*3.64,.51,2.56),Vector3(2.05,.86,1.04),"99704f",true)
		_lamp(Vector3(side*3.65,5.9,3.9))
	block(Vector3(-4.12,2.25,-3.80),Vector3(1.76,.52,.12),"50695c")
	_letters("上楼 →",Vector3(-4.12,2.25,-3.72),.005)

func toggle_window() -> void:
	opened=not opened
	if window_tween: window_tween.kill()
	window_tween=create_tween().set_parallel(true)
	for i in shutters.size():
		window_tween.tween_property(shutters[i],"rotation:y",(1 if i==0 else -1)*1.45 if opened else 0.0,.30)
