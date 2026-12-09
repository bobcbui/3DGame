extends RefCounted

const Plan := preload("res://games/princess/estate_harbor_plan.gd")
const Market := preload("res://games/princess/estate_market_scenery.gd")
const Kit := preload("res://games/princess/estate_atlas_crossings.gd")
const Gate := preload("res://games/princess/assets/atlas_old_lane_ivy_gate.glb")
const Bay := preload("res://games/princess/assets/atlas_old_lane_projecting_bay.glb")
const Gallery := preload("res://games/princess/assets/atlas_old_port_canal_arcade.glb")
const Guard := preload("res://games/princess/assets/atlas_old_lane_guard.glb")
const Oak := preload("res://games/princess/assets/lakeside_round_oak.glb")
const FlowerBed := preload("res://games/princess/assets/atlas_port_flower_bed.glb")
const HangingLantern := preload("res://games/princess/assets/atlas_market_hanging_lantern.glb")
const Goods := preload("res://games/princess/assets/outing_porcelain.glb")
const Masonry := preload("res://games/princess/assets/rosewatch_stone.gdshader")
const Grain := preload("res://games/cultivation/assets/yunling_limestone.webp")


static func build(world, parent: Node3D) -> void:
	var root := Node3D.new()
	root.name = "OldPortDistrict"
	parent.add_child(root)
	var stone := ShaderMaterial.new()
	stone.shader = Masonry
	stone.set_shader_parameter("aggregate",Grain)
	stone.set_shader_parameter("pigment",Color("a8aaa5"))
	_lane(world,root,stone)
	_canal(world,root,stone)


static func add_bay(world, house: Node3D, depth: float, horizontal: float) -> void:
	var bay: Node3D = world.Landmark.place(house,Bay,Vector3(horizontal,3.22,depth*.5+.11))
	bay.name = "JettiedWindowBay"
	world._finish_stone(bay)


static func _lane(world,root: Node3D,stone: ShaderMaterial) -> void:
	var gate_site := Plan.town_point(Plan.Layout.data.old_town.gate)
	var arch: Node3D = world.Landmark.place(root,Gate,world.ground(gate_site))
	arch.name = "HillsideIvyGate"
	world._finish_stone(arch)
	for side: float in [-1.0,1.0]:
		world.solid(arch,Vector3(side*2.96,1.69,0),Vector3(1.73,5.47,2.61))
	world.solid(arch,Vector3(0,5.15,0),Vector3(4.21,.85,2.61))
	_lantern(world,root,arch.to_global(Vector3(-2.76,3.58,1.51)))
	_steps(world,root,stone,-7.4,-18.8,12,"HillsideStepsLower")
	_steps(world,root,stone,-25.0,-37.5,13,"HillsideStepsUpper")
	for stride in 5:
		var at := Plan.town+Vector2(-48.84,-4.2-float(stride)*3.0)
		_guard(world,root,at)
	var tree: Node3D = world.Landmark.place(root,Oak,world.ground(Plan.town+Vector2(-51.6,-6.83)),1.04,1.12)
	world.solid(tree,Vector3.UP*1.03,Vector3(.81,2.36,.81))
	for offsets: Vector2 in [Vector2(-48.3,-11.10),Vector2(-42.25,-18.7),Vector2(-48.4,-20.1),Vector2(-42.2,-32.1)]:
		_bed(world,root,Plan.town+offsets,PI*.5,.61)
	var pots := Plan.town+Vector2(-48.1,-18.72)
	world.Landmark.place(root,Goods,world.ground(pots),.68,.59)


static func _steps(world,root: Node3D,stone: ShaderMaterial,from_z: float,to_z: float,count: int,title: String) -> void:
	var point := Plan.town_point(Plan.Layout.data.old_town.gate)
	var stride := absf(to_z-from_z)/count
	var treads: Array[Transform3D] = []
	var start_y: float = world.Geo.floor_at(Vector2(point.x,Plan.town.y+from_z+.66))
	var profile := PackedVector2Array([Vector2(Plan.town.y+from_z+.66,start_y+.012)])
	for i in count:
		var at := Vector2(point.x,Plan.town.y+lerpf(from_z,to_z,(i+.5)/count))
		var top: float = world.Geo.floor_at(at)
		for along: float in [-1.0,1.0]:
			for cross: float in [-2.66,0.0,2.66]:
				top = maxf(top,world.Geo.floor_at(at+Vector2(cross,along*stride*.5)))
		top += .043
		var seam := .24 if i%2==0 else -.29
		var cuts := PackedFloat32Array([-2.68,-.91+seam,.84+seam,2.68])
		for j in range(1,cuts.size()):
			var block := Vector3(cuts[j]-cuts[j-1]-.022,.29,stride+.015)
			var center := Vector3(at.x+(cuts[j]+cuts[j-1])*.5,top-.144,at.y)
			treads.append(Transform3D(Basis.from_scale(block),center))
		profile.append(Vector2(at.y,top+.014))
	world.Field.batch_mesh(root,title,BoxMesh.new(),treads,171.0,stone)
	var end_z := Plan.town.y+to_z-.65
	profile.append(Vector2(end_z,world.Geo.floor_at(Vector2(point.x,end_z))+.016))
	var collision := SurfaceTool.new()
	collision.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1,profile.size()):
		var first := profile[i-1]
		var last := profile[i]
		Kit._quad(collision,Vector3(point.x-2.68,first.y,first.x),Vector3(point.x+2.68,first.y,first.x),
			Vector3(point.x-2.68,last.y,last.x),Vector3(point.x+2.68,last.y,last.x))
	Market._walkable(root,collision,title+"Walkway")


static func _guard(world,root: Node3D,at: Vector2) -> void:
	var p: Vector3 = world.ground(at)
	var guard: Node3D = world.Landmark.place(root,Guard,p,PI*.5)
	world._finish_stone(guard)
	world.solid(guard,Vector3.UP*.58,Vector3(2.98,1.15,.36))


static func _bed(world,root: Node3D,at: Vector2,yaw: float,scale: float) -> void:
	var model: Node3D = world.Landmark.place(root,FlowerBed,world.ground(at),yaw,scale)
	world._finish_stone(model)
	world.solid(model,Vector3.UP*.21,Vector3(1.92,.44,.91))


static func _lantern(world,root: Node3D,at: Vector3) -> void:
	var lamp: Node3D = world.Landmark.place(root,HangingLantern,at)
	world.lighting.register_lantern(lamp)
	(lamp.get_node("LanternSocket") as Node3D).position = Vector3.DOWN*.57


static func _canal(world,root: Node3D,stone: ShaderMaterial) -> void:
	var plan: Array = Plan.Layout.data.old_town.promenade
	var water: Array = Plan.Layout.data.old_town.canal
	for i in 2:
		var center := Plan.town+Vector2(plan[0],plan[2]-(i+.5)*24.0)
		_arcade(world,root,center,i)
		_bed(world,root,center+Vector2(1.9,7.91),PI*.5,.63)
		var goods := center+Vector2(1.73,-8.08)
		world.Landmark.place(root,Goods,world.ground(goods),.49,.68)
	var banks: Array[Transform3D] = []
	for side: float in [-1.0,1.0]:
		var bank_x := float(water[0])+side*float(water[1])
		for i in 31:
			var z := -38.8+float(i)*2.4
			var at := Plan.town+Vector2(bank_x,z)
			var sill: float = world.Geo.floor_at(at+Vector2(side*1.75,0))
			var cap := maxf(sill-.08,float(water[4])+.56)
			var bottom := float(water[4])-1.14
			banks.append(Transform3D(Basis.from_scale(Vector3(.67,cap-bottom,2.395)),Vector3(at.x,(cap+bottom)*.5,at.y)))
			banks.append(Transform3D(Basis.from_scale(Vector3(.85,.21,2.41)),Vector3(at.x,cap+.043,at.y)))
		for z: float in [-13.7,-6.3,6.8,17.3,27.2]:
			var curb := Plan.town+Vector2(bank_x+side*.86,z)
			if side<0.0: _guard(world,root,curb)
			_bed(world,root,curb+Vector2(side*1.15,1.22),PI*.5,.70)
	world.Field.batch_mesh(root,"SurveyedCanalQuayMasonry",BoxMesh.new(),banks,386.0,stone)
	for z: float in [-33.6,-8.0,12.1,29.7]:
		var tree_at := Plan.town+Vector2(-83.45,z)
		world.Landmark.place(root,Oak,world.ground(tree_at),z*.43,.69 if z<0.0 else .91)
	var low := Plan.town+Vector2(float(water[0])-float(water[1])-1.6,water[2]-2.0)
	var high := Plan.town+Vector2(float(water[0])+float(water[1])+1.6,water[3]+2.0)
	world.stream.atlas_water.set_shader_parameter("canal_bounds",Vector4(low.x,low.y,high.x,high.y))


static func _arcade(world,root: Node3D,center: Vector2,index: int) -> void:
	var model: Node3D = world.Landmark.place(root,Gallery,world.ground(center))
	model.name = "CanalArcade%d" % index
	world._finish_stone(model)
	for i in range(-2,3):
		world.solid(model,Vector3(-2.22,1.37,i*6.0),Vector3(.88,2.76,.81))
	for z: float in [-9.0,3.0,9.0]:
		world.solid(model,Vector3(2.31,2.20,z),Vector3(.61,4.40,5.98))
	for z: float in [-5.03,-.97]:
		world.solid(model,Vector3(2.31,2.18,z),Vector3(.58,4.36,1.96))
	for z: float in [-9.0,-3.0,3.0,9.0]:
		_lantern(world,root,model.to_global(Vector3(-.16,4.42,z)))
