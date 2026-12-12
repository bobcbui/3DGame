extends RefCounted

const Plan := preload("res://games/princess/estate_harbor_plan.gd")
const Kit := preload("res://games/princess/estate_atlas_crossings.gd")
const Terrace := preload("res://games/princess/estate_market_scenery.gd")
const Shop := preload("res://games/princess/assets/atlas_garden_sage_shop.glb")
const GardenHouse := preload("res://games/princess/assets/atlas_garden_limestone_house.glb")
const Bed := preload("res://games/princess/assets/atlas_garden_blue_white_bed.glb")
const Armillary := preload("res://games/princess/assets/atlas_garden_armillary.glb")
const Forge := preload("res://games/princess/assets/atlas_workshop_forge.glb")
const Lumber := preload("res://games/princess/assets/atlas_workshop_lumber.glb")
const Maple := preload("res://games/princess/assets/atlas_workshop_autumn_maple.glb")
const Mill := preload("res://games/princess/assets/atlas_workshop_watermill.glb")
const Wheel := preload("res://games/princess/assets/atlas_workshop_waterwheel.glb")
const Gate := preload("res://games/princess/assets/atlas_port_arcade.glb")
const WorkshopHouse := preload("res://games/princess/assets/atlas_scribes_house.glb")
const Oak := preload("res://games/princess/assets/atlas_woodland_ancient_oak.glb")
const Rock := preload("res://games/princess/assets/lakeside_limestone.glb")
const Lantern := preload("res://games/princess/assets/atlas_market_hanging_lantern.glb")
const River := preload("res://games/princess/assets/estate_river_current.gdshader")
const Stone := preload("res://games/princess/assets/rosewatch_stone.gdshader")
const LimestoneGrain := preload("res://games/cultivation/assets/yunling_limestone.webp")

var _wheel: Node3D


func build(world,parent: Node3D) -> void:
	var garden := Node3D.new()
	garden.name = "HarborGardenSquare"
	parent.add_child(garden)
	_garden(world,garden)
	var workshops := Node3D.new()
	workshops.name = "HarborWorkshopStreet"
	parent.add_child(workshops)
	_workshops(world,workshops)


func step(delta: float,observer: Vector3) -> void:
	if is_instance_valid(_wheel) and _wheel.global_position.distance_squared_to(observer)<180.0*180.0:
		_wheel.rotate_object_local(Vector3.BACK,delta*.31)


func _garden(world,root: Node3D) -> void:
	var center := Plan.garden_site("circle")
	var radius := float(Plan.Layout.data.garden.circle[2])
	world.stream.ground_material.set_shader_parameter("garden_circle",Vector4(center.x,center.y,radius,1))
	_circle_inlay(world,root,center,radius)
	var shelf := Plan.garden_site("shelf")
	world.stream.ground_material.set_shader_parameter("garden_escarpment",Vector4(shelf.x,shelf.y,7.40,6.57))
	var storefront := _building(world,root,Shop,"SageGardenShop",Plan.garden_site("shop"),PI*.5)
	world.solid(storefront,Vector3.UP*2.73,Vector3(7.24,5.74,6.35))
	_lantern(world,root,storefront.to_global(Vector3(2.82,3.24,3.56)))
	var house := _building(world,root,GardenHouse,"PaleGardenHouse",Plan.garden_site("house"),-PI*.5)
	world.solid(house,Vector3.UP*2.73,Vector3(7.56,5.50,6.16))
	world.solid(house,Vector3(-4.62,1.71,-.13),Vector3(3.36,3.56,5.74))
	_lantern(world,root,house.to_global(Vector3(2.65,3.13,3.42)))
	var arch := _building(world,root,Armillary,"BronzeArmillaryArch",Plan.garden_site("armillary"),-.06)
	for x: float in [-2.32,2.32]:
		world.solid(arch,Vector3(x,1.96,0),Vector3(.72,3.92,1.12))
	world.solid(arch,Vector3.UP*.78,Vector3(1.72,1.56,1.41))
	var tree: Node3D = world.Landmark.place(root,Oak,world.ground(Plan.town+Vector2(-.82,13.62)),.63,.78)
	tree.name = "GardenTerraceOak"
	world.solid(tree,Vector3.UP*1.18,Vector3(.85,2.36,.84))
	var front_tree: Node3D = world.Landmark.place(root,Oak,world.ground(Plan.town+Vector2(-5.70,33.48)),1.15,.67)
	world.solid(front_tree,Vector3.UP*1.08,Vector3(.84,2.16,.84))
	var flowers: Array[Transform3D] = []
	for degrees: float in [21.0,43.0,69.0,123.0,146.0,257.0,282.0,307.0,333.0]:
		var heading := deg_to_rad(degrees)
		var at := center+Vector2.from_angle(heading)*(radius+1.59)
		var turn := -heading-PI*.5
		var scale := .94+.09*sin(heading*3.0)
		var basis := Basis(Vector3.UP,turn).scaled(Vector3.ONE*scale)
		var foot: Vector3 = world.ground(at)
		flowers.append(Transform3D(basis,foot))
		var collision := world.solid(root,foot+Vector3.UP*.13,Vector3(3.51,.39,1.75)*scale) as StaticBody3D
		collision.rotation.y = turn
	Kit._batch(world,root,Bed,"BlueHydrangeasAndWhiteDaisies",flowers,142.0)
	_retaining_wall(world,root)
	_garden_stairs(world,root)
	var stones: Array[Transform3D] = []
	var scrub: Array[Transform3D] = []
	for i in 8:
		var x := -1.25+float(i)*1.22
		var at := Plan.town+Vector2(x,16.02+.53*sin(i*.89))
		var scale := Vector3(1.52+.16*cos(i),1.51+.34*sin(i*2.0),1.13)
		stones.append(Transform3D(Basis(Vector3.UP,.24*sin(i*2.91)).scaled(scale),
			world.ground(at)+Vector3.UP*.26))
		var shrub := at-Vector2(.13,.52)
		scrub.append(Transform3D(Basis(Vector3.UP,i*1.12).scaled(Vector3.ONE*(.93+i%3*.18)),world.ground(shrub)))
	_rock_strata(world,root,"ExposedGardenLimestone",stones)
	world.Field.batch(root,world.Field.Model.FLOWERS,scrub,1,138.0)


func _circle_inlay(world,root: Node3D,center: Vector2,radius: float) -> void:
	var anchor: Vector3 = world.ground(center)
	var stonework := ArrayMesh.new()
	for row: Array in [[.255,.045,Color("a69974")],[.183,.058,Color("e4d9b6")]]:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var finish := StandardMaterial3D.new()
		finish.albedo_color = row[2]
		finish.roughness = .91
		finish.cull_mode = BaseMaterial3D.CULL_DISABLED
		tool.set_material(finish)
		var offset := Vector3.UP*float(row[1])-anchor
		var inner := radius-float(row[0])
		var outer := radius+float(row[0])
		for i in 72:
			var first := Vector2.from_angle(TAU*(float(i)+.023)/72.0)
			var last := Vector2.from_angle(TAU*(float(i)+.977)/72.0)
			Kit._quad(tool,world.ground(center+first*inner)+offset,world.ground(center+first*outer)+offset,
				world.ground(center+last*inner)+offset,world.ground(center+last*outer)+offset)
		tool.generate_normals()
		tool.commit(stonework)
	var paving := MeshInstance3D.new()
	paving.name = "JointedCircularPavingInlay"
	paving.position = anchor
	paving.mesh = stonework
	paving.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	paving.visibility_range_end = 180.0
	root.add_child(paving)


func _garden_stairs(world,root: Node3D) -> void:
	var section: Array = Plan.Layout.data.garden.steps
	var low := Plan.town+Vector2(section[0],section[2])
	var high := Plan.town+Vector2(section[1],section[2])
	var base: Vector3 = world.ground(low)+Vector3.UP*.055
	var finish: Vector3 = world.ground(high)+Vector3.UP*.059
	var material := ShaderMaterial.new()
	material.shader = Stone
	material.set_shader_parameter("aggregate",LimestoneGrain)
	material.set_shader_parameter("pigment",Color("b8b4a2"))
	var collision := SurfaceTool.new()
	collision.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stones: Array[Transform3D] = []
	var open_steps := 2
	var tread_count := 28
	var last := base
	for i in tread_count:
		var a := base.lerp(finish,float(i)/tread_count)
		var b := base.lerp(finish,float(i+1)/tread_count)
		var center := (a+b)*.5
		var at := Vector2(center.x,center.z)
		var top := maxf(b.y,world.Geo.floor_at(at)+.065)
		stones.append(Transform3D(Basis.from_scale(Vector3(.373,.30,2.35)),
			Vector3(center.x,top-.15,center.z)))
		var next := Vector3(b.x,top+.013,b.z)
		Kit._quad(collision,last-Vector3.BACK*1.175,last+Vector3.BACK*1.175,
			next-Vector3.BACK*1.175,next+Vector3.BACK*1.175)
		last = next
		if i < open_steps: continue
		for side: float in [-1.0,1.0]:
			var side_y := top+.24
			var post := Vector3(center.x,side_y,center.z+side*1.30)
			stones.append(Transform3D(Basis.from_scale(Vector3(.374,.61,.29)),post))
	var rail_start := base.lerp(finish,float(open_steps)/tread_count)
	for side: float in [-1.0,1.0]:
		var rail := world.solid(root,(rail_start+finish)*.5+Vector3(0,.24,side*1.30),
			Vector3(rail_start.distance_to(finish),.48,.30)) as StaticBody3D
		rail.rotation.z = atan2(finish.y-base.y,finish.x-base.x)
	world.Field.batch_mesh(root,"GardenRisingStoneTreads",BoxMesh.new(),stones,165.0,material)
	Terrace._walkable(root,collision,"GardenStairWalkway")


func _retaining_wall(world,root: Node3D) -> void:
	var finish := ShaderMaterial.new()
	finish.shader = Stone
	finish.set_shader_parameter("aggregate",LimestoneGrain)
	finish.set_shader_parameter("pigment",Color("b2b4a3"))
	var blocks: Array[Transform3D] = []
	for i in 9:
		var at := Plan.town+Vector2(-.80+float(i)*1.10,17.65-.29*cos(float(i)*.52))
		var front := at+Vector2(0,.44)
		var back := at-Vector2(0,.52)
		var low: float = world.Geo.floor_at(front)-.19
		var high: float = world.Geo.floor_at(back)+.43
		var rows := maxi(1,ceili((high-low)/.58))
		for n in rows:
			var height := (high-low)/float(rows)
			var size := Vector3(1.08,height-.020,.97)
			var origin := Vector3(at.x,low+(float(n)+.50)*height,at.y+.08*cos(i*2.12+n*2.35))
			blocks.append(Transform3D(Basis.from_scale(size),origin))
		var cap := Vector3(at.x,high,at.y)
		blocks.append(Transform3D(Basis.from_scale(Vector3(1.09,.19,1.10)),cap))
		world.solid(root,Vector3(at.x,(low+high)*.5,at.y),Vector3(1.10,high-low+.2,.98))
	world.Field.batch_mesh(root,"GardenRetainingAshlar",BoxMesh.new(),blocks,174.0,finish)


func _workshops(world,root: Node3D) -> void:
	var bounds: Array = Plan.Layout.data.workshops.street
	world.stream.ground_material.set_shader_parameter("workshop_paving",Vector4(Plan.town.x+float(bounds[0]),
		Plan.town.x+float(bounds[1]),Plan.town.y+float(bounds[2]),float(bounds[3])))
	var forge := _building(world,root,Forge,"OpenBlacksmithForge",Plan.workshop_site("forge"),PI)
	_open_workshop(world,root,forge,10.08,5.24)
	world.solid(forge,Vector3(-2.32,1.05,-1.02),Vector3(2.88,2.11,1.94))
	world.solid(forge,Vector3(-2.32,.52,1.08),Vector3(1.47,1.05,.92))
	world.solid(forge,Vector3(2.39,.58,-1.64),Vector3(3.64,1.16,.90))
	var ember := OmniLight3D.new()
	ember.name = "ForgeEmberLight"
	ember.position = Vector3(-2.30,.86,.57)
	ember.light_color = Color("ff9b44")
	ember.light_energy = .82
	ember.omni_range = 4.75
	forge.add_child(ember)
	var shed := _building(world,root,Lumber,"CoveredLumberRacks",Plan.workshop_site("lumber"),.018)
	_open_workshop(world,root,shed,8.56,4.27)
	for x: float in [-2.11,2.08]:
		world.solid(shed,Vector3(x,1.34,-.42),Vector3(3.75,2.68,2.35))
	for i in 3:
		var at := Plan.town+Vector2(-46.3-float(i)*8.35,50.65+float(i)*.24)
		var home := _building(world,root,WorkshopHouse,"TiledWorkshopHouse%d" % i,at,PI+(i-1)*.06,world.Landmark.TOWN_SCALE)
		world.solid(home,Vector3.UP*2.55,Vector3(7.25,6.65,7.30))
		_lantern(world,root,home.to_global(Vector3(-1.68,3.01,3.90)))
	var west := _building(world,root,Gate,"WorkshopStreetArch",Plan.workshop_site("gate"),PI*.5,.89)
	for x: float in [-3.24,3.24]:
		world.solid(west,Vector3(x,1.84,0),Vector3(.77,3.68,1.44))
		_lantern(world,root,west.to_global(Vector3(x,3.15,.94)))
	for row: Vector3 in [Vector3(-29.8,50.0,.93),Vector3(-27.1,38.05,.76),Vector3(-52.0,38.5,.86),Vector3(-62.9,49.1,.73)]:
		var tree: Node3D = world.Landmark.place(root,Maple,world.ground(Plan.town+Vector2(row.x,row.y)),row.x*.21,row.z)
		world.solid(tree,Vector3.UP*1.04,Vector3(.53,2.08,.53))
	_mill(world,root)


func _open_workshop(world,root: Node3D,model: Node3D,width: float,depth: float) -> void:
	world.solid(model,Vector3(0,1.65,-depth*.46),Vector3(width,3.33,.36))
	for side: float in [-.48,0.0,.48]:
		world.solid(model,Vector3(side*width,1.69,depth*.42),Vector3(.40,3.38,.41))
	for side: float in [-.34,.34]:
		_lantern(world,root,model.to_global(Vector3(side*width,3.22,depth*.49)))


func _mill(world,root: Node3D) -> void:
	var above := Plan.workshop_site("mill")
	world.stream.ground_material.set_shader_parameter("mill_escarpment",Vector4(above.x,above.y,12.8,10.3))
	var mill := _building(world,root,Mill,"UpperLimestoneMill",above,PI*.5)
	world.solid(mill,Vector3.UP*4.08,Vector3(5.25,8.28,5.85))
	var axle := mill.to_global(Vector3(.32,4.42,3.67))
	_wheel = world.Landmark.place(root,Wheel,axle,PI*.5,1.17)
	_wheel.name = "TurningWoodenMillWheel"
	for offset: Vector2 in [Vector2(-6.1,-2.3),Vector2(-3.9,6.4),Vector2(3.7,5.4),Vector2(8.3,-2.9)]:
		var p := above+offset
		world.Landmark.place(root,Maple,world.ground(p),offset.x*.77,.54+.15*absf(sin(offset.x)))
	var ledges: Array[Transform3D] = []
	for i in 9:
		var at := above+Vector2(7.99+.38*sin(i*1.19),-6.45+float(i)*1.36)
		var size := Vector3(2.02+.23*cos(i*2.1),2.82+.44*sin(i*.8),1.31)
		ledges.append(Transform3D(Basis(Vector3.UP,PI*.5+.34*cos(i)).scaled(size),
			world.ground(at)+Vector3.UP*.61))
	_rock_strata(world,root,"WatermillLimestoneLedges",ledges)
	var data: Array = Plan.Layout.data.workshops.cascade
	var start := Plan.town_point(data[0])
	var end := Plan.town_point(data[1])
	var material := ShaderMaterial.new()
	material.shader = River
	Plan.Atlas.bind_water_field(material)
	var lower := start.min(end)-Vector2.ONE*7.0
	var upper := start.max(end)+Vector2.ONE*7.0
	material.set_shader_parameter("surveyed_river",Vector4(lower.x,lower.y,upper.x,upper.y))
	world.lighting.water_materials.append(material)
	var cross := start.direction_to(end).orthogonal()
	var anchor: Vector3 = world.ground(start)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 22:
		for column in 9:
			for corner: int in [0,1,2,1,3,2]:
				var u := float(column+corner%2)/9.0
				var v := float(row+(corner>>1))/22.0
				var p := start.lerp(end,v)+cross*(u-.5)*lerpf(2.28,4.03,v)
				var height: float = maxf(world.Geo.floor_at(p),Plan.Atlas.water_level(p)-.23)
				tool.set_uv(Vector2(u,v))
				tool.set_uv2(Vector2(1,0))
				tool.add_vertex(Vector3(p.x,height+.23,p.y)-anchor)
	var current := MeshInstance3D.new()
	current.name = "MillTailraceCascade"
	current.position = anchor
	current.mesh = tool.commit()
	current.material_override = material
	current.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	current.visibility_range_end = 310.0
	root.add_child(current)


func _rock_strata(world,root: Node3D,title: String,rocks: Array[Transform3D]) -> void:
	Kit._batch(world,root,Rock,title,rocks,300.0)
	var batch := root.get_node(NodePath(title)) as MultiMeshInstance3D
	batch.material_override = world.Highlands._weathered_stone(Color("90998c"),.41)
	for rock: Transform3D in rocks:
		var size := rock.basis.get_scale()
		world.solid(root,rock.origin,Vector3(1.36,.73,1.18)*size)


func _building(world,root: Node3D,asset: PackedScene,title: String,at: Vector2,angle: float,scale := 1.0) -> Node3D:
	var model: Node3D = world.Landmark.place(root,asset,world.ground(at),angle,scale)
	model.name = title
	world._finish_stone(model,true)
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		part.visibility_range_end = 420.0
	return model


func _lantern(world,root: Node3D,at: Vector3) -> void:
	var lamp: Node3D = world.Landmark.place(root,Lantern,at)
	world.lighting.register_lantern(lamp,true)
	(lamp.get_node("LanternSocket") as Node3D).position.y = -.58
