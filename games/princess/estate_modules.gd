extends RefCounted
## Three-metre bays with a shared boundary between neighboring rooms.
const Geometry := preload("res://engine/geometry/prop_geometry.gd")
const PARTS := ["floor","wall","window","entrance","roof","garden","coop"]
const TITLES := ["石基木地板","灰泥墙","花格窗","门洞","蓝瓦顶","菜畦","鸡舍"]
const PRICE := [4,2,3,2,4,2,5]
const OAK := Color("935837")
const TRIM := Color("e2af6f")
const PLASTER := Color("ffebbd")
const SLATE := Color("466487")
static var cache := {}
static var paint: StandardMaterial3D
static var pane: StandardMaterial3D

static func mesh(id: String) -> ArrayMesh:
	if cache.has(id): return cache[id]
	if not paint:
		paint = StandardMaterial3D.new()
		paint.vertex_color_use_as_albedo = true
		paint.vertex_color_is_srgb = true
		paint.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		paint.roughness = .86
	var g := Geometry.Builder.new()
	match id:
		"floor":
			Geometry._box(g,Vector3(0,-.36,0),Vector3(3,.60,3),Color("858994"))
			for i in 10:
				Geometry._box(g,Vector3(0,-.03,i*.3-1.35),Vector3(3,.06,.297),TRIM.darkened(.035*(i%4)))
		"wall","window","entrance":
			for side in [-1.,1.]:
				Geometry._box(g,Vector3(side*1.43,1.4,0),Vector3(.14,2.8,.22),OAK)
				Geometry._box(g,Vector3(side*.995,1.2,0),Vector3(.73,2.4,.14),PLASTER)
				Geometry._box(g,Vector3(side*.655,1.2,0),Vector3(.09,2.4,.18),OAK)
			Geometry._box(g,Vector3(0,2.6,0),Vector3(2.75,.4,.16),PLASTER)
			for y in [2.38,2.74]: Geometry._box(g,Vector3(0,y,0),Vector3(3,.12,.21),OAK)
			if id!="entrance":
				var h := 1.0 if id=="window" else 2.4
				Geometry._box(g,Vector3(0,h*.5,0),Vector3(1.29,h,.14),PLASTER)
				Geometry._box(g,Vector3(0,.13,0),Vector3(3,.26,.19),OAK)
			if id=="entrance":
				for j in 4:
					Geometry._box(g,Vector3(0,-.105-j*.17,.13+j*.27),Vector3(1.58-j*.06,.2,.29),Color("95949b").lightened(.04*j))
				Geometry._box(g,Vector3(.89,2.27,.17),Vector3(.23,.045,.34),OAK)
				Geometry._box(g,Vector3(.89,1.98,.25),Vector3(.18,.045,.18),OAK)
				for side in [-1.,1.]:
					Geometry._tube(g,[Vector3(side*.68,2.05,.11),Vector3(side*.34,2.39,.11)],[.046,.046],6,TRIM)
			if id=="window":
				Geometry._box(g,Vector3(0,1,0),Vector3(1.52,.1,.37),TRIM)
				Geometry._box(g,Vector3(0,1.7,0),Vector3(.06,1.4,.09),OAK)
				Geometry._box(g,Vector3(0,1.82,0),Vector3(1.28,.06,.09),OAK)
		"roof":
			Geometry._box(g,Vector3(0,2.84,0),Vector3(3.14,.11,3.14),OAK)
			for i in 4:
				var rot := Basis(Vector3.UP,i*PI*.5)
				for j in 6:
					var r := 1.61-j*.27
					var y := 2.87+j*.15
					var a := rot*Vector3(-r,y,r)
					var b := rot*Vector3(r,y,r)
					var c := rot*Vector3(r-.27,y+.17,r-.27)
					var d := rot*Vector3(.27-r,y+.17,r-.27)
					g.face(a,b,c,SLATE.lightened(.035*j))
					g.face(a,c,d,SLATE.lightened(.035*j))
					Geometry._tube(g,[a,b],[.033,.033],6,SLATE.darkened(.22))
				Geometry._tube(g,[rot*Vector3(1.61,2.9,1.61),Vector3(0,3.8,0)],[.062,.044],7,SLATE.lightened(.3))
		"garden","coop":
			Geometry._box(g,Vector3(0,-.29,0),Vector3(2.84,.74,2.84),Color("674537"))
			for i in 4:
				var rot := Basis(Vector3.UP,i*PI*.5)
				for y in ([.17,.54] if id=="coop" else [.13]):
					Geometry._tube(g,[rot*Vector3(-1.4,y,1.4),rot*Vector3(1.4,y,1.4)],[.072,.072],6,TRIM)
				Geometry._box(g,rot*Vector3(1.4,.23,1.4),Vector3(.16,.76 if id=="coop" else .39,.16),OAK)
			if id=="coop":
				Geometry._box(g,Vector3(0,.42,-.87),Vector3(1.5,.74,.84),TRIM)
				Geometry._box(g,Vector3(0,.85,-.87),Vector3(1.73,.16,1.04),SLATE)
				Geometry._box(g,Vector3(0,.33,-.44),Vector3(.44,.5,.03),Color("523b36"))
			else:
				for i in 5: Geometry._box(g,Vector3(i*.52-1.04,.09,0),Vector3(.41,.13,2.62),Color("895333"))
		"wheat":
			for i in 5:
				for j in 6:
					var p := Vector3(i*.52-1.04,0,j*.42-1.05)
					for n in [-1.,0.,1.]:
						var stem := p+Vector3(n*.12,.62+.13*sin(i+j+n),.03*n)
						Geometry._tube(g,[p,stem],[.023,.012],5,Color("85aa50"))
						Geometry._tube(g,[stem,stem+Vector3(n*.05,.12,0),stem+Vector3(n*.08,.23,0)],[.02,.052,.004],6,Color("ffbf46"))
		"hen":
			for side in [-1.,1.]:
				Geometry._tube(g,[Vector3(side*.08,0,0),Vector3(side*.08,.23,0)],[.016,.027],6,TRIM)
				Geometry._tube(g,[Vector3(side*.12,.3,.08),Vector3(side*.18,.27,0),Vector3(side*.14,.28,-.22)],[.06,.09,.01],8,OAK)
			Geometry._tube(g,[Vector3(0,.4,-.31),Vector3(0,.27,-.08),Vector3(0,.27,.08),Vector3(0,.46,.18)],[.024,.18,.167,.082],12,TRIM)
			Geometry._lathe(g,Vector3(0,0,.18),[Vector2(.08,.4),Vector2(.12,.48),Vector2(.095,.56),Vector2(0,.6)],PLASTER,12)
			Geometry._tube(g,[Vector3(0,.49,.27),Vector3(0,.46,.38)],[.045,.001],6,Color("ed9328"))
			Geometry._tube(g,[Vector3(0,.56,.13),Vector3(0,.602,.18),Vector3(0,.59,.25)],[.025,.053,.017],7,Color("d83f32"))
			for side in [-1.,1.]:
				Geometry._tube(g,[Vector3(side*.078,.515,.24),Vector3(side*.099,.515,.26)],[.019,.009],7,Color("2d2434"))
	cache[id] = g.finish(paint)
	return cache[id]

static func display(parent: Node3D,id: String) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh(id)
	part.visibility_range_end = 145.
	parent.add_child(part)
	return part

static func build(world, row: Dictionary) -> Node3D:
	var root := Node3D.new()
	world.outside.add_child(root)
	root.position = Vector3(row.x,row.y,row.z)
	root.rotation.y = row.turn*PI*.5
	display(root,row.id)
	if row.id=="window":
		if not pane:
			pane = StandardMaterial3D.new()
			pane.resource_name = "Lead glass blue"
			pane.albedo_color = Color("72afbf96")
			pane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			pane.roughness = .54
		var glass := MeshInstance3D.new()
		var sheet := BoxMesh.new()
		sheet.size = Vector3(1.24,1.36,.012)
		sheet.material = pane
		glass.mesh = sheet
		glass.position.y = 1.69
		glass.visibility_range_end = 85.
		root.add_child(glass)
		world.lighting.bind_windows(root)
	if row.id=="entrance":
		var bracket := Node3D.new()
		bracket.position = Vector3(.89,1.02,.25)
		root.add_child(bracket)
		var bulb := MeshInstance3D.new()
		var lens := CylinderMesh.new()
		lens.radial_segments = 6
		lens.top_radius = .095
		lens.bottom_radius = .074
		lens.height = .26
		bulb.mesh = lens
		bulb.material_override = world.lighting._garden_glass
		bulb.position.y = 1.1
		bulb.visibility_range_end = 70.
		bracket.add_child(bulb)
		world.lighting.register_lantern(bracket,true)
	match row.id:
		"floor": world.solid(root,Vector3(0,-.33,0),Vector3(3,.66,3))
		"roof": world.solid(root,Vector3(0,2.9,0),Vector3(3,.2,3))
		"wall","window": world.solid(root,Vector3(0,1.4,0),Vector3(3,2.8,.18))
		"entrance":
			for side in [-1.,1.]: world.solid(root,Vector3(1.055*side,1.2,0),Vector3(.89,2.4,.2))
			world.solid(root,Vector3(0,2.6,0),Vector3(3,.4,.2))
			var slope: StaticBody3D = world.solid(root,Vector3(0,-.36,.51),Vector3(1.36,.12,1.34))
			slope.rotation.x = atan(.62)
		"garden","coop":
			world.solid(root,Vector3(0,-.27,0),Vector3(2.85,.78,2.85))
			if row.id=="coop":
				world.solid(root,Vector3(0,.45,-.87),Vector3(1.6,.9,.9))
				if row.get("hen",false):
					var bird := display(root,"hen")
					bird.name = "Hen"
					bird.position = Vector3(.3,.13,.4)
			elif row.get("ready",0)>0:
				var crop := display(root,"wheat")
				crop.name = "Wheat"
				crop.position.y = .12
	return root
