extends RefCounted

const Plan := preload("res://games/princess/estate_harbor_plan.gd")
const Kit := preload("res://games/princess/estate_atlas_crossings.gd")
const Gallery := preload("res://games/princess/assets/atlas_market_stone_gallery.glb")
const Belfry := preload("res://games/princess/assets/atlas_market_bell_tower.glb")
const HangingLantern := preload("res://games/princess/assets/atlas_market_hanging_lantern.glb")
const Ring := preload("res://games/princess/assets/atlas_frontier_meadow_ring.glb")
const Planter := preload("res://games/princess/assets/atlas_port_flower_bed.glb")
const Current := preload("res://games/princess/assets/estate_river_current.gdshader")
const Limestone := preload("res://games/princess/assets/rosewatch_stone.gdshader")
const Grain := preload("res://games/cultivation/assets/yunling_limestone.webp")
const ARCH_BAY := 6.8
const GALLERY_HALF_WIDTH := 14.0


static func build(world, parent: Node3D) -> void:
	var district := Node3D.new()
	district.name = "MarketGalleryDistrict"
	parent.add_child(district)
	_gallery(world,district)
	_terrace(world,district)
	var tower: Node3D = world.Landmark.place(district,Belfry,world.ground(Plan.market_site("belfry")),.08)
	tower.name = "MarketBellTower"
	world._finish_stone(tower)
	world.solid(tower,Vector3.UP*4.90,Vector3(6.35,10.35,6.35))
	_ridge(world,district)


static func _gallery(world,parent: Node3D) -> void:
	var floor := Plan.market_site("gallery")
	var model: Node3D = world.Landmark.place(parent,Gallery,world.ground(floor),PI)
	model.name = "FourBayStoneGallery"
	world._finish_stone(model)
	for i in range(-2,3):
		world.solid(model,Vector3(i*ARCH_BAY,1.42,2.19),Vector3(.94,2.84,1.07))
	world.solid(model,Vector3(0,2.54,-2.37),Vector3(28.08,5.26,.71))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var threshold := PackedVector2Array([Vector2(-2.47,.20),Vector2(2.92,.20),Vector2(3.67,.022)])
	for i in range(1,threshold.size()):
		var a := threshold[i-1]
		var b := threshold[i]
		Kit._quad(tool,Vector3(-GALLERY_HALF_WIDTH,a.y,a.x),Vector3(GALLERY_HALF_WIDTH,a.y,a.x),
			Vector3(-GALLERY_HALF_WIDTH,b.y,b.x),Vector3(GALLERY_HALF_WIDTH,b.y,b.x))
	_walkable(model,tool,"WalkableGalleryFloor")
	for i in 4:
		var bay := (i-1.5)*ARCH_BAY
		var center := model.to_global(Vector3(bay,4.84,1.98))
		var lamp: Node3D = world.Landmark.place(parent,HangingLantern,center)
		lamp.name = "MarketGalleryLantern%d" % i
		world.lighting.register_lantern(lamp)
		(lamp.get_node("LanternSocket") as Node3D).position = Vector3.DOWN*.57
		var planter: Node3D = world.Landmark.place(parent,Planter,world.ground(floor+Vector2(bay-2.38,-4.04)),.11,.70)
		world._finish_stone(planter)
		world.solid(planter,Vector3.UP*.23,Vector3(1.84,.46,.89))


static func _walkable(parent: Node3D,tool: SurfaceTool,title: String) -> void:
	tool.generate_normals()
	var collision := CollisionShape3D.new()
	var shape := tool.commit().create_trimesh_shape()
	shape.backface_collision = true
	collision.shape = shape
	var paving := StaticBody3D.new()
	paving.name = title
	paving.add_child(collision)
	parent.add_child(paving)


static func _terrace(world,parent: Node3D) -> void:
	var center := Plan.market_site("terrace")
	var treads: Array[Transform3D] = []
	var stone := ShaderMaterial.new()
	stone.shader = Limestone
	stone.set_shader_parameter("pigment",Color("a39f92"))
	stone.set_shader_parameter("aggregate",Grain)
	var profile := PackedVector2Array([Vector2(center.x-4.28,world.ground(center-Vector2(4.28,0)).y+.009)])
	for i in 7:
		var at := center+Vector2(-3.18+float(i)*.93,0.0)
		var top: float = world.Geo.floor_at(at)
		for x: float in [-.45,.45]:
			for z: float in [-3.68,0.0,3.68]:
				top = maxf(top,world.Geo.floor_at(at+Vector2(x,z)))
		top += .039
		treads.append(Transform3D(Basis.from_scale(Vector3(.937,.31,7.4)),Vector3(at.x,top-.155,at.y)))
		profile.append(Vector2(at.x,top+.009))
		for side: float in [-1.0,1.0]:
			var wall := at + Vector2(0,side*4.19)
			var base: Vector3 = world.ground(wall)+Vector3.UP*.21
			var block := Vector3(.97,.55,.70)
			treads.append(Transform3D(Basis.from_scale(block),base))
			world.solid(parent,base,block)
	world.Field.batch_mesh(parent,"MarketTerraceSteps",BoxMesh.new(),treads,174.0,stone)
	profile.append(Vector2(center.x+3.52,world.ground(center+Vector2(3.52,0)).y+.011))
	var collision := SurfaceTool.new()
	collision.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1,profile.size()):
		var a := profile[i-1]
		var b := profile[i]
		var left := center.y-3.70
		var right := center.y+3.70
		Kit._quad(collision,Vector3(a.x,a.y,left),Vector3(a.x,a.y,right),
			Vector3(b.x,b.y,left),Vector3(b.x,b.y,right))
	_walkable(parent,collision,"MarketTerraceWalkway")


static func _ridge(world,parent: Node3D) -> void:
	var ridge: Array = Plan.Layout.data.market.ridge
	var crest := Plan.market_pixel(ridge)
	world.stream.ground_material.set_shader_parameter("market_cliffs",
		Vector4(crest.x,crest.y,ridge[2]*Plan.Atlas.METRES_PER_PIXEL,ridge[3]*Plan.Atlas.METRES_PER_PIXEL))
	var ring: Array = Plan.Layout.data.market.ring
	var spot: Vector3 = world.ground(Plan.market_pixel(ring))
	var monument: Node3D = world.Landmark.place(parent,Ring,spot-Vector3.UP*2.79,PI*.5-.16,ring[2])
	monument.name = "HarborRidgeRing"
	var rock := world.Highlands._weathered_stone(Color("81919c"),.49) as ShaderMaterial
	for part: MeshInstance3D in monument.find_children("*","MeshInstance3D",true,false):
		part.material_override = rock
		part.visibility_range_end = 980.0
		part.create_trimesh_collision()
	var rng := RandomNumberGenerator.new()
	rng.seed = 86219
	var pines: Array[Transform3D] = []
	var shrubs: Array[Transform3D] = []
	for i in 165:
		var turn := rng.randf_range(0,TAU)
		var at := crest+Vector2(cos(turn)*70.0,sin(turn)*38.0)*sqrt(rng.randf())
		var foot: Vector3 = world.ground(at)
		var normal: Vector3 = world.Geo.floor_normal(at)
		if foot.y<6.0 or normal.y<.73 or (at.distance_to(Vector2(spot.x,spot.z))<22.0 and foot.y>51.0): continue
		var scale := rng.randf_range(.88,1.73)
		var basis := Basis(Vector3.UP,turn).scaled(Vector3(scale,scale*1.26,scale))
		if i%3==0: shrubs.append(Transform3D(basis,foot))
		else: pines.append(Transform3D(basis,foot))
	world.Field.batch(parent,world.Field.Model.PINE,pines,1,700.0)
	world.Field.batch(parent,world.Field.Model.BROADLEAF,shrubs,0,635.0)
	_cascade(world,parent)


static func _cascade(world,parent: Node3D) -> void:
	var endpoints: Array = Plan.Layout.data.market.cascade
	var head := Plan.market_pixel(endpoints[0])
	var end := Plan.market_pixel(endpoints[1])
	var axis := head.direction_to(end)
	var across := axis.orthogonal()
	var material := ShaderMaterial.new()
	material.shader = Current
	Plan.Atlas.bind_water_field(material)
	var low := head.min(end)-Vector2.ONE*19.0
	var high := head.max(end)+Vector2.ONE*19.0
	material.set_shader_parameter("surveyed_river",Vector4(low.x,low.y,high.x,high.y))
	world.lighting.water_materials.append(material)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 42:
		for column in 14:
			for corner: int in [0,1,2,1,3,2]:
				var u := float(column+(corner%2))/14.0
				var t := float(row+(corner>>1))/42.0
				var center := head.lerp(end,t)+across*sin(t*PI)*1.12
				var side := lerpf(3.17,5.32,t)*(u*2.0-1.0)
				var p := center+across*side
				var y: float = maxf(world.Geo.floor_at(center),world.Geo.floor_at(p))
				p += axis*(.48+.24*sin(t*TAU+u*TAU*2.0))
				tool.set_uv(Vector2(u,t))
				tool.set_uv2(Vector2(1,0))
				tool.add_vertex(Vector3(p.x,y+.24,p.y))
	var water := MeshInstance3D.new()
	water.name = "HarborRidgeCascade"
	water.mesh = tool.commit()
	water.material_override = material
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.visibility_range_end = 890.0
	parent.add_child(water)
	var basin := SurfaceTool.new()
	basin.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 6:
		for column in 8:
			for corner: int in [0,1,2,1,3,2]:
				var uv := Vector2(float(column+(corner%2))/8.0,float(row+(corner>>1))/6.0)
				var p := end+across*((uv.x-.5)*19.2)+axis*((uv.y-.46)*21.3-5.6)
				basin.set_uv(uv)
				basin.set_uv2(Vector2.ZERO)
				basin.add_vertex(Vector3(p.x,Plan.Atlas.water_level(p)+.15,p.y))
	var foam := MeshInstance3D.new()
	foam.name = "HarborRidgeBasinFoam"
	foam.mesh = basin.commit()
	foam.material_override = material
	foam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	foam.visibility_range_end = 890.0
	parent.add_child(foam)
