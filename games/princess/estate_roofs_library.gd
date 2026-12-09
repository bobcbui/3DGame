extends RefCounted

const Plan := preload("res://games/princess/estate_harbor_plan.gd")
const Kit := preload("res://games/princess/estate_atlas_crossings.gd")
const Terrace := preload("res://games/princess/estate_market_scenery.gd")
const House := preload("res://games/princess/assets/atlas_rooftop_blue_house.glb")
const LowerHouse := preload("res://games/princess/assets/atlas_rooftop_lower_houses.glb")
const Rail := preload("res://games/princess/assets/atlas_rooftop_arched_rail.glb")
const Belfry := preload("res://games/princess/assets/atlas_rooftop_blue_belfry.glb")
const Wing := preload("res://games/princess/assets/atlas_reading_court_wing.glb")
const Books := preload("res://games/princess/assets/atlas_reading_court_book_wall.glb")
const Basin := preload("res://games/princess/assets/atlas_reading_court_tree_basin.glb")
const Oak := preload("res://games/princess/assets/atlas_reading_court_shade_oak.glb")
const CornerHouse := preload("res://games/princess/assets/atlas_rooftop_terrace_house.glb")
const Lantern := preload("res://games/princess/assets/atlas_market_hanging_lantern.glb")
const FlowerBed := preload("res://games/princess/assets/atlas_garden_blue_white_bed.glb")
const Ring := preload("res://games/princess/assets/atlas_frontier_meadow_ring.glb")
const Paving := preload("res://games/princess/assets/estate_court_paving.gdshader")
const Stone := preload("res://games/princess/assets/rosewatch_stone.gdshader")
const Limestone := preload("res://games/cultivation/assets/yunling_limestone.webp")


static func library_floor() -> float:
	return float(Plan.Layout.data.library.court[2])+.16


static func build(world,parent: Node3D) -> void:
	var paving := ShaderMaterial.new()
	paving.shader = Paving
	paving.set_shader_parameter("aggregate",Limestone)
	var roof_root := Node3D.new()
	roof_root.name = "SlopingRoofPromenade"
	parent.add_child(roof_root)
	_rooftops(world,roof_root,paving)
	var library := Node3D.new()
	library.name = "ReadingCourt"
	parent.add_child(library)
	_reading_court(world,library,paving)
	_lookout(world,parent)


static func _rooftops(world,root: Node3D,paving: ShaderMaterial) -> void:
	var plan: Dictionary = Plan.Layout.data.roof_walk
	var path := Plan.Atlas.Crossing.new()
	path.half_width = float(plan.half_width)
	for row: Array in plan.profile:
		var at := Plan.town+Vector2(row[0],plan.z)
		path.grade.append(Vector3(at.x,row[1],at.y))
	for i: int in [0,path.grade.size()-1]:
		var mark := path.grade[i]
		path.grade[i].y = world.Geo.floor_at(Vector2(mark.x,mark.z))+.043
	var anchor := path.grade[0]
	var deck := Node3D.new()
	deck.name = "BlueRoofStonePromenade"
	deck.position = anchor
	root.add_child(deck)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var skirt := SurfaceTool.new()
	skirt.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rails: Array[Transform3D] = []
	for i in range(1,path.grade.size()):
		var start := path.grade[i-1]
		var end := path.grade[i]
		var across := Vector3.BACK*path.half_width
		_stair_flight(surface,start-anchor,end-anchor,across)
		_foundation_skirt(world,skirt,start,end,anchor,across,i in [3,5])
		for side: float in [-1.0,1.0]:
			var count := maxi(1,roundi(start.distance_to(end)/3.6))
			for segment in count:
				var lo := start.lerp(end,float(segment)/count)+across*side
				var hi := start.lerp(end,float(segment+1)/count)+across*side
				# Preserve vertical posts while the arch module follows the slope.
				var basis := Basis((hi-lo)/3.6,Vector3.UP,Vector3.BACK)
				rails.append(Transform3D(basis,(lo+hi)*.5))
	_skin(deck,surface,"JointedLimestoneTreads",paving)
	var retaining := ShaderMaterial.new()
	retaining.shader = Stone
	retaining.set_shader_parameter("aggregate",Limestone)
	retaining.set_shader_parameter("pigment",Color("b1ad98"))
	_skin(deck,skirt,"ContinuousMasonryRetainingFaces",retaining)
	var collision := CollisionShape3D.new()
	var walking := Kit._deck_mesh(anchor,path,true).create_trimesh_shape()
	walking.backface_collision = true
	collision.shape = walking
	var floor := StaticBody3D.new()
	floor.name = "ConnectedRoofWalkingSurface"
	floor.add_child(collision)
	deck.add_child(floor)
	Kit._batch(world,root,Rail,"LowArchedRoofParapets",rails,305.0)
	var row_foundations: Array[Transform3D] = []
	for span: Vector2 in [Vector2(-13.0,-3.20),Vector2(-3.20,6.60),Vector2(6.60,16.40),
		Vector2(16.40,20.65),Vector2(27.25,34.80)]:
		var middle := (span.x+span.y)*.5
		var at := Plan.town+Vector2(middle,plan.z)
		var base: Vector3 = world.ground(at)
		var crown := 22.08 if middle>26.0 else 19.95
		var scale := Vector3((span.y-span.x-.019)/9.8,(crown-base.y+.17)/3.54,1)
		var foot := base-Vector3.UP*.29
		row_foundations.append(Transform3D(Basis.from_scale(scale),foot))
		world.solid(root,foot+Vector3.UP*(1.51*scale.y),Vector3(9.79,3.01,5.63)*scale)
	Kit._batch(world,root,LowerHouse,"VaultedHouseFoundations",row_foundations,315.0,true)
	var blue_roofs: Array[Transform3D] = []
	for row: Vector3 in [Vector3(-7.7,-50.55,.94),Vector3(.88,-51.24,1.04),Vector3(9.29,-50.80,.94),
		Vector3(17.18,-50.3,.86),Vector3(25.55,-50.78,1.02),Vector3(33.2,-52.15,.87)]:
		var at := Plan.town+Vector2(row.x,row.y)
		var base: Vector3 = world.ground(at)
		var turn := sin(row.x*.9)*.14
		var size := Vector3.ONE*row.z
		blue_roofs.append(Transform3D(Basis(Vector3.UP,turn).scaled(size),base))
		var wall: StaticBody3D = world.solid(root,base+Vector3.UP*(1.47*row.z),Vector3(7.12,2.94,5.57)*size)
		wall.rotation.y = turn
	Kit._batch(world,root,House,"BlueTileHouses",blue_roofs,315.0,true)
	var overlook := _model(world,root,CornerHouse,"BalconyHouseAtRoofEdge",world.ground(Plan.town+Vector2(-4.06,-36.62)),PI)
	world.solid(overlook,Vector3.UP*3.63,Vector3(7.64,7.30,6.12))
	_hanging_lamp(world,root,overlook.to_global(Vector3(2.30,7.03,3.62)))
	var pavilion: Array = plan.pavilion
	var bell_at := Plan.town_point(pavilion)
	var bell := _model(world,root,Belfry,"GlazedDomeBellPavilion",Vector3(bell_at.x,pavilion[2],bell_at.y),0)
	for i in 8:
		var turn := TAU*float(i)/8.0+PI/8.0
		var at := Vector2.from_angle(turn)*2.31
		world.solid(bell,Vector3(at.x,1.67,at.y),Vector3(.73,3.33,.72))
	for row: Vector3 in [Vector3(-8.05,19.95,-2.38),Vector3(7.43,19.95,2.44),Vector3(18.4,19.95,-2.45),Vector3(28.5,22.08,2.48)]:
		var p := Vector3(Plan.town.x+row.x,row.y,Plan.town.y+float(plan.z)+row.z)
		var planter := _model(world,root,FlowerBed,"BlueFlowersAtParapet",p,0,.61)
		world.solid(planter,Vector3.UP*.17,Vector3(3.28,.39,1.62))
	for offset: Vector2 in [Vector2(9.24,-40.72),Vector2(20.32,-40.72)]:
		var p := Plan.town+offset
		world._place_lantern(p,true,19.95)


static func _stair_flight(tool: SurfaceTool,a: Vector3,b: Vector3,width: Vector3) -> void:
	var rise := b.y-a.y
	if absf(rise)<.095:
		Kit._quad(tool,a+width,a-width,b+width,b-width)
		return
	var count := ceili(absf(rise)/.165)
	for i in count:
		var start := a.lerp(b,float(i)/count)
		var end := a.lerp(b,float(i+1)/count)
		var tread := Vector3(end.x,start.y,end.z)
		Kit._quad(tool,start+width,start-width,tread+width,tread-width)
		if rise>0:
			Kit._quad(tool,tread-width,tread+width,end-width,end+width)
		else:
			Kit._quad(tool,tread+width,tread-width,end+width,end-width)


static func _foundation_skirt(world,tool: SurfaceTool,a: Vector3,b: Vector3,anchor: Vector3,width: Vector3,fascia: bool) -> void:
	for side: float in [-1.0,1.0]:
		var cuts := maxi(1,ceili(a.distance_to(b)/3.6))
		for i in cuts:
			var first := a.lerp(b,float(i)/cuts)+width*side
			var last := a.lerp(b,float(i+1)/cuts)+width*side
			var base_a: Vector3 = world.ground(Vector2(first.x,first.z))-Vector3.UP*.14
			var base_b: Vector3 = world.ground(Vector2(last.x,last.z))-Vector3.UP*.14
			if fascia:
				base_a.y = first.y-.24
				base_b.y = last.y-.24
			if side>0:
				Kit._quad(tool,first-anchor,base_a-anchor,last-anchor,base_b-anchor)
			else:
				Kit._quad(tool,base_a-anchor,first-anchor,base_b-anchor,last-anchor)


static func _reading_court(world,root: Node3D,paving: ShaderMaterial) -> void:
	var at := Plan.library_site("court")
	var base := Vector3(at.x,library_floor(),at.y)
	root.position = base
	var platform := SurfaceTool.new()
	platform.begin(Mesh.PRIMITIVE_TRIANGLES)
	var width := 9.52
	var front := 6.63
	var back := -8.62
	Kit._quad(platform,Vector3(-width,0,back),Vector3(width,0,back),Vector3(-width,0,front),Vector3(width,0,front))
	for i in 16:
		var u := lerpf(-width,width,float(i)/16.0)
		var v := lerpf(-width,width,float(i+1)/16.0)
		var edge_u: Vector3 = world.ground(at+Vector2(u,9.76))-base-Vector3.UP*.18
		var edge_v: Vector3 = world.ground(at+Vector2(v,9.76))-base-Vector3.UP*.18
		Kit._quad(platform,Vector3(u,0,front),Vector3(v,0,front),edge_u,edge_v)
	_skin(root,platform,"WornFlagstonesOfTheReadingCourt",paving)
	Terrace._walkable(root,platform,"ReadingCourtWalkingSurface")
	var apse := _model(world,root,Books,"BooksInTheRecessedStoneApse",Vector3(0,0,-6.36),0)
	world.solid(apse,Vector3(0,2.08,-2.16),Vector3(17.30,4.26,.52))
	world.solid(apse,Vector3(0,.28,-.67),Vector3(5.02,.58,1.19))
	for x: float in [-5.45,5.45]:
		world.solid(apse,Vector3(x,.45,-.47),Vector3(3.10,.90,.65))
		_hanging_lamp(world,root,apse.position+Vector3(x*.75,3.82,.82))
	for side: float in [-1.0,1.0]:
		var wing := _model(world,root,Wing,"WesternLimestoneCloister" if side<0 else "EasternLimestoneCloister",
			Vector3(side*7.59,0,.05),-side*PI*.5)
		world.solid(wing,Vector3(0,2.01,-1.61),Vector3(13.52,4.1,.47))
		for x: float in [-6.41,-2.14,2.14,6.41]:
			world.solid(wing,Vector3(x,1.74,1.45),Vector3(.72,3.48,.67))
		for x: float in [-4.27,0.0,4.27]:
			world.solid(wing,Vector3(x,.40,-.91),Vector3(2.92,.80,.64))
		for x: float in [-4.26,1.92,5.68]:
			var socket := root.to_local(wing.to_global(Vector3(x,3.66,1.23)))
			_hanging_lamp(world,root,socket)
	var planter := _model(world,root,Basin,"CircularFlowerBedUnderTheOak",Vector3(2.09,0,-.84),.36)
	_model(world,root,Oak,"ReadingCourtShadeOak",planter.position+Vector3.UP*.25,-.42,.79)
	var rim := StaticBody3D.new()
	rim.position = planter.position+Vector3.UP*.15
	root.add_child(rim)
	var shape := CollisionShape3D.new()
	var ring := CylinderShape3D.new()
	ring.radius = 2.06
	ring.height = .52
	shape.shape = ring
	rim.add_child(shape)
	world.solid(root,planter.position+Vector3.UP*1.24,Vector3(.66,2.48,.64))


static func _lookout(world,root: Node3D) -> void:
	var ridge: Array = Plan.Layout.data.library.lookout
	var at := Plan.town_point(ridge)
	world.stream.ground_material.set_shader_parameter("reading_bluffs",Vector4(at.x,at.y,ridge[2],ridge[3]))
	var lookout := _model(world,root,Belfry,"RidgeLookoutAboveReadingCourt",world.ground(at+Vector2(.84,1.82)),.37,.82)
	for part: MeshInstance3D in lookout.find_children("*","MeshInstance3D",true,false):
		part.visibility_range_end = 530.0
	for i in 8:
		var compass := TAU*float(i)/8.0+PI/8.0
		var column := Vector2.from_angle(compass)*2.31
		world.solid(lookout,Vector3(column.x,1.64,column.y),Vector3(.72,3.33,.72))
	var arch := _model(world,root,Ring,"RuinedLookoutArch",world.ground(at+Vector2(-15.65,9.38))-Vector3.UP*2.25,.93,.46)
	var rock: ShaderMaterial = world.Highlands._weathered_stone(Color("9aa7ab"),.44)
	for part: MeshInstance3D in arch.find_children("*","MeshInstance3D",true,false):
		part.material_override = rock
		part.create_trimesh_collision()
	var pines: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 12474
	for i in 145:
		var angle := rng.randf_range(0,TAU)
		var spread := sqrt(rng.randf())
		var p := at+Vector2(cos(angle)*42.0,sin(angle)*30.0)*spread
		var ground: Vector3 = world.ground(p)
		if world.Geo.floor_normal(p).y<.70 or p.distance_squared_to(at)<30.0:
			continue
		var scale := rng.randf_range(.67,1.34)
		pines.append(Transform3D(Basis(Vector3.UP,angle).scaled(Vector3.ONE*scale),ground))
	world.Field.batch(root,world.Field.Model.PINE,pines,1,490.0)


static func _skin(parent: Node3D,tool: SurfaceTool,title: String,paint: Material) -> void:
	tool.generate_normals()
	var skin := MeshInstance3D.new()
	skin.name = title
	skin.mesh = tool.commit()
	skin.material_override = paint
	parent.add_child(skin)


static func _model(world,root: Node3D,asset: PackedScene,title: String,p: Vector3,turn: float,scale := 1.0) -> Node3D:
	var model: Node3D = world.Landmark.place(root,asset,p,turn,scale)
	model.name = title
	world._finish_stone(model,true)
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		part.visibility_range_end = 380.0
	return model


static func _hanging_lamp(world,root: Node3D,point: Vector3) -> void:
	var model: Node3D = world.Landmark.place(root,Lantern,point)
	world.lighting.register_lantern(model)
	(model.get_node("LanternSocket") as Node3D).position.y = -.57
