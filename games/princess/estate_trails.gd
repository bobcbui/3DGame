extends RefCounted

const Geo := preload("res://games/princess/estate_survey.gd")
const Hoof := preload("res://games/princess/assets/field_hoof.glb")
const Paw := preload("res://games/princess/assets/field_paw.glb")
const Bush := preload("res://games/princess/assets/field_browsed_bush.glb")
const Shard := preload("res://games/princess/assets/field_red_quartz.glb")
const TRAILS := [
	[Vector2(0,-577),Vector2(8,-585),Vector2(17,-598),Vector2(23,-607)],
	[Geo.CAMPS[1],Vector2(-363,-1525),Vector2(-348,-1541),Vector2(-339,-1556)],
	[Geo.CAMPS[2],Vector2(503,-3042),Vector2(514,-3052),Vector2(527,-3064)],
	[Geo.CAMPS[3],Vector2(110,-4748),Vector2(102,-4758),Vector2(96,-4771)]
]
const CLUES := [
	["泥地上的分瓣蹄印","蹄印通向东北侧浅滩","新梢上有角鹿的齿痕","角鹿饮水处"],
	["林狼爪印","四趾爪印沿河岸延伸","草叶上挂着狼毛","河谷兽径"],
	["散落的碎晶","新裂开的赤岩石片","碎晶在岩壁下聚集","幼岩兽的采食地"],
	["巨像的石痕","碎石上的青色晶屑","岩壁留下沉重的擦痕","古岩巨像巢穴"]
]
const BASK_BANK:=Vector2(-265,-1566)
const WOLF_GROVE:=Vector2(-360,-1573)
const NAMES := ["角鹿蹄印","林狼爪印","岩兽碎晶","巨像石痕"]
const BRIDGE_ASSET := preload("res://games/princess/assets/lakeside_ashlar_bridge.glb")
const PENNANT := preload("res://games/princess/assets/field_stable_pennant.glb")
const ARCH := preload("res://games/princess/assets/field_coach_arch.glb")
var roads := [AStar2D.new(),AStar2D.new()]
var junctions := {}
var pins := {}

func build(world) -> void:
	world.Landmark.place(world.outside,PENNANT,world.ground(Vector2(21,11)))
	world.Landmark.place(world.outside,PENNANT,world.ground(world.STABLE_SITE+Vector2(3,2)))
	world.Landmark.place(world.outside,ARCH,world.ground(world.GARAGE+Vector2(0,9)))
	var deck:=Vector3(Geo.BRIDGE.x,Geo.river_level(Geo.BRIDGE.y)+1.14,Geo.BRIDGE.y)
	world.Landmark.place(world.outside,BRIDGE_ASSET,deck-Vector3.UP*.035)
	world.solid(world.outside,deck-Vector3.UP*.13,Vector3(35,.26,5.5))
	for side: float in [-1.,1.]:
		world.solid(world.outside,deck+Vector3(0,.48,side*2.65),Vector3(35,.96,.16))
	world._path(Geo.FORD_ROAD.slice(0,2),3.8,"",Color("b4a17d"),.072)
	world._path(Geo.FORD_ROAD.slice(3),3.8,"",Color("b4a17d"),.072)
	var stones: Array[Transform3D]=[]
	for i in 19:
		var offset:=Vector2((i%10-4.5)*2.7,(i%2*2-1)*(2.6+sin(i)*.8))
		var stone:=Transform3D(Basis(Vector3.UP,i*1.7).scaled(Vector3(.65,.29,.72)),world.ground(Geo.FORD+offset))
		stones.append(stone)
	world.Field.batch(world.outside,world.Field.Model.STONES,stones,0,110)
	var warm_rock:=BASK_BANK
	var basking: Array[Transform3D]=[Transform3D(Basis(Vector3.UP,.42).scaled(Vector3(1.4,.32,1.18)),world.ground(warm_rock))]
	world.Field.batch(world.outside,world.Field.Model.STONES,basking,0,110)
	_drinking_pool(world)

	for region in TRAILS.size():
		var path: Array=TRAILS[region]
		var stamps:Array[Transform3D]=[]
		for leg in range(1,path.size()):
			var a: Vector2=path[leg-1]
			var b: Vector2=path[leg]
			var direction:=a.direction_to(b)
			var count:=maxi(2,roundi(a.distance_to(b)/1.45))
			for i in count:
				var pos:=a.lerp(b,float(i)/count)+direction.orthogonal()*(.13 if i%2 else -.13)
				var lift:=.15 if Geo.on_road(pos,Geo.HUNT_ROAD,3.0) else .035
				var basis:=Basis(Vector3.UP,atan2(-direction.x,-direction.y)).scaled(Vector3.ONE*(1.52 if region<2 else .33))
				stamps.append(Transform3D(basis,world.ground(pos)+Vector3.UP*lift))
		_trail_instances(world.outside,Hoof if region==0 else (Paw if region==1 else Shard),stamps)
		world.Landmark.place(world.outside,Bush if region<2 else Shard,world.ground(path[2]),region*.8,1.20)
		if region==0: world.Landmark.place(world.outside,Bush,world.ground(path[2]+Vector2(1,.25)),.8,.8)
	for label in {"石滩浅渡":Geo.FORD,"河谷石桥":Geo.BRIDGE}:
		var point: Vector2=Geo.FORD if label=="石滩浅渡" else Geo.BRIDGE
		world._placard(world.outside,label,world.ground(point-Vector2(20,-2))+Vector3.UP*2.1,Color("ffebb9"),40)
	var tiger_prints: Array[Transform3D]=[]
	for i in Geo.TIGER_TRAIL.size()-1:
		var start: Vector2=Geo.TIGER_TRAIL[i]
		var end: Vector2=Geo.TIGER_TRAIL[i+1]
		var direction:=start.direction_to(end)
		for j in 16:
			var at:=start+direction*(j*.86)+direction.orthogonal()*(.20 if j%2 else -.20)
			tiger_prints.append(Transform3D(Basis(Vector3.UP,atan2(-direction.x,-direction.y)).scaled(Vector3.ONE*2.4),world.ground(at)+Vector3.UP*.15))
		world._placard(world.outside,["巨大的梅花爪印","石壁上的白毛","新鲜的虎爪印"][i],world.ground(start)+Vector3.UP*.85,Color("fff1cf"),17)
	_trail_instances(world.outside,Paw,tiger_prints)
	var limestone:=ShaderMaterial.new()
	limestone.shader=preload("res://engine/rendering/landscape/field_stone.gdshader")
	limestone.set_shader_parameter("stone_paint",preload("res://games/cultivation/assets/yunling_limestone.webp"))
	limestone.set_shader_parameter("lichen",.19)
	var asset:=preload("res://games/cultivation/assets/models/yunling_crags.glb")
	for ledge: Vector4 in [Vector4(-30,-9,1.33,.36),Vector4(-24,-18,.94,.58),Vector4(-18,-24,.91,.43),
			Vector4(-4,-28,.67,.75),Vector4(12,-25,.57,.3),Vector4(-29,7,.86,.71)]:
		var p:=Geo.WHITE_CRAG+Vector2(ledge.x,ledge.y)
		var base: Vector3=world.ground(p)
		for side in 6:
			base.y=minf(base.y,Geo.floor_at(p+Vector2.from_angle(side*TAU/6)*3.5*ledge.z))
		var rock: Node3D=world.Landmark.place(world.outside,asset,base-Vector3.UP*.75,ledge.w,ledge.z)
		for face: MeshInstance3D in rock.find_children("*","MeshInstance3D",true,false):
			face.material_override=limestone
			face.visibility_range_end=200
			face.create_trimesh_collision()


	pins=world.PINS.duplicate()
	pins.merge(world.Woodland.pins())
	pins.merge(world.Riverside.pins())
	pins.merge(world.Country.pins())
	pins.merge(world.Wetlands.pins())
	pins.merge(world.Coast.pins())
	pins.merge(world.Winter.pins())
	pins.merge(world.Frontier.pins())
	junctions={Vector2(0,14):"庭院岔口",Vector2(21,12):"马厩风向旗",Vector2(-46,12):"车馆拱门",world.HORSE_SITE:"马场北口",Geo.FORK:"河谷岔口",Geo.EAST_FORK:"河谷东岸"}
	junctions[world.Lakefront.OVERLOOK_PATH[0]] = "湖畔步道岔口"
	for vehicle in 2:
		var graph:AStar2D=roads[vehicle]
		for line: Array in [world.STABLE_PATH,world.HUNT_PATH,world.FIELD_LINK,world.RACE_PATH,world.CART_ROAD,world.CART_SHORTCUT,Geo.HUNT_ROAD,
				[Vector2(0,14),world.FOUNTAIN,world.DOCK],[Vector2(0,14),world.RANGE_SITE],
				[Vector2(21,12),Vector2(22,12)],[world.ARMORY,Vector2(36,7)],[world.GARAGE,Vector2(-36,7)]]:
			_link(graph,line)
		if vehicle==0:
			var banks := Geo.Atlas.canal_ends
			var lane_x := float(Geo.Harbor.Layout.data.old_town.promenade[0])
			_link(graph,[banks[0],banks[1],Vector2(Geo.Harbor.town.x+lane_x,Geo.Harbor.town.y),Geo.Harbor.town])
			_link(graph,Geo.FORD_ROAD)
			_link(graph,[Geo.HUNT_ROAD[2]]+Geo.TIGER_TRAIL)
			_link(graph,world.Lakefront.OVERLOOK_PATH)
			_link(graph,world.Lakefront.COVE_PATH)
			_link(graph,Geo.route_points(Geo.HEADLAND_GRADE))
			_link(graph,Geo.LAKE_BRIDGE_PATH)
			_link(graph,Geo.route_points(Geo.ISLAND_GRADE))
			for path: Array in world.Woodland.routes(): _link(graph,path)
			for path: Array in world.Country.routes(): _link(graph,path)
			for path: Array in world.Wetlands.routes(): _link(graph,path)
			for path: Array in world.Coast.routes(): _link(graph,path)
			for path: Array in world.Winter.routes(): _link(graph,path)
			for path: Array in world.Frontier.routes(): _link(graph,path)
			_link(graph,Geo.route_points(Geo.Atlas.winter_dock_grade()))
			var mountain: Dictionary = world.Highlands.Layout.data
			for pass_route: Array in [mountain.main]+mountain.branches+[mountain.rope_span]:
				var centerline: Array[Vector2] = []
				for row: Array in pass_route: centerline.append(Geo.Atlas.to_world(Vector2(row[0],row[1])))
				_link(graph,centerline)
			for route: Dictionary in Geo.Atlas.ROUTES.data:
				if route.name not in ["月下街桥","田园河湾长桥","田园北路","港城步道","青渠石桥"]: continue
				var connection: Array[Vector2] = []
				for row: Array in route.trace: connection.append(Geo.Atlas.to_world(Vector2(row[0],row[1])))
				_link(graph,connection)
				if route.name=="月下街桥":
					var landmark := Geo.Atlas.position_of(50)
					var access := graph.get_point_position(graph.get_closest_point(landmark))
					_link(graph,[access,landmark])
			for spec: Array in world.Riverside.Plan.data.routes:
				var line: Array[Vector2] = []
				for row: Array in spec[2]: line.append(Geo.Atlas.to_world(Vector2(row[0],row[1])))
				_link(graph,line)
			for spec: Array in world.Ruins.Plan.data.routes:
				var shoreline: Array[Vector2] = []
				for row: Array in spec[4]: shoreline.append(Geo.Atlas.to_world(Vector2(row[0],row[1])))
				_link(graph,shoreline)
	for title: String in world.Woodland.pins(): junctions[pins[title]] = title
	for title: String in world.Riverside.pins(): junctions[pins[title]] = title
	for title: String in world.Country.pins(): junctions[pins[title]] = title
	for title: String in world.Wetlands.pins(): junctions[pins[title]] = title
	for title: String in world.Coast.pins(): junctions[pins[title]] = title
	for title: String in world.Winter.pins(): junctions[pins[title]] = title
	for title: String in world.Frontier.pins(): junctions[pins[title]] = title

func _drinking_pool(world) -> void:
	var bed:=PlaneMesh.new()
	bed.size=Vector2(40,31)
	bed.subdivide_width=35
	bed.subdivide_depth=27
	var arrays:=bed.get_mesh_arrays()
	var colors:=PackedColorArray()
	for vertex: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
		var pos:=Geo.DRINK+Vector2(vertex.x,vertex.z)
		colors.append(Color(clampf((2.50-Geo.floor_at(pos))/.60,0,1),0,0))
	arrays[Mesh.ARRAY_COLOR]=colors
	var water:=ArrayMesh.new()
	water.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var surface:=MeshInstance3D.new()
	surface.name="DrinkingPool"
	surface.mesh=water
	surface.position=Vector3(Geo.DRINK.x,2.50,Geo.DRINK.y)
	var material:=ShaderMaterial.new()
	material.shader=preload("res://games/princess/assets/estate_shallows.gdshader")
	surface.material_override=material
	surface.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.outside.add_child(surface)
	var grass:Array[Transform3D]=[]
	var rock:Array[Transform3D]=[]
	for i in 40:
		var angle:=float(i)*TAU/40
		var pos:=Geo.DRINK+Vector2(cos(angle)*(10.8+sin(i)),sin(angle)*(7.2+cos(i*1.7)))
		var at: Vector3=world.ground(pos)
		if at.y<2.47: continue
		if i%5==0: rock.append(Transform3D(Basis(Vector3.UP,angle).scaled(Vector3(.55,.38,.48)),at))
		elif i%3!=0: grass.append(Transform3D(Basis(Vector3.UP,angle).scaled(Vector3(.78,1.22,.82)),at))
	world.Field.batch(world.outside,world.Field.Model.GRASS,grass,0,70)
	world.Field.batch(world.outside,world.Field.Model.STONES,rock,0,110)
	var willows:Array[Transform3D]=[]
	for point: Vector2 in [Geo.DRINK+Vector2(13,-6),Geo.DRINK+Vector2(-4,-14)]:
		willows.append(Transform3D(Basis(Vector3.UP,point.x).scaled(Vector3.ONE*.82),world.ground(point)))
	world.Field.batch(world.outside,world.Field.Model.WILLOW,willows,0,220)

func _trail_instances(parent: Node3D,asset: PackedScene,stamps: Array[Transform3D]) -> void:
	var source:=asset.instantiate() as Node3D
	var part:=source as MeshInstance3D if source is MeshInstance3D else source.find_children("*","MeshInstance3D",true,false)[0] as MeshInstance3D
	var local:=part.transform
	var ancestor:=part.get_parent() as Node3D
	while ancestor!=source and ancestor!=null:
		local=ancestor.transform*local
		ancestor=ancestor.get_parent() as Node3D
	var transforms:Array[Transform3D]=[]
	for stamp in stamps: transforms.append(stamp*local)
	preload("res://games/cultivation/cultivation_field_models.gd").batch_mesh(parent,"TrailSigns",part.mesh,transforms,105)

	source.free()

func _link(graph: AStar2D,line: Array) -> void:
	var previous: int=-1
	for location: Vector2 in line:
		var id:=graph.get_closest_point(location) if graph.get_point_count()>0 else -1
		if id<0 or graph.get_point_position(id)!=location:
			id=graph.get_available_point_id()
			graph.add_point(id,location)
		if previous>=0 and previous!=id and not graph.are_points_connected(previous,id): graph.connect_points(previous,id)
		previous=id

static func clue(at: Vector2,reach: float) -> Vector2i:
	var found:=Vector2i(-1,-1)
	for region in TRAILS.size():
		for i in TRAILS[region].size():
			var gap:=at.distance_to(TRAILS[region][i])
			if gap<reach:
				found=Vector2i(region,i)
				reach=gap
	return found

func direction_at(at: Vector2,destination: Vector2,yaw: float,car: bool) -> String:
	if not destination.is_finite() or at.distance_to(destination)<9: return ""
	var graph:AStar2D=roads[int(car)]
	for node: Vector2 in junctions:
		if at.distance_to(node)>10: continue
		var route:=graph.get_point_path(graph.get_closest_point(node),graph.get_closest_point(destination))
		var next:=destination
		for p in route:
			if node.distance_to(p)>5:
				next=p
				break
		var caption: String="标记地点"
		var nearest:=50.0
		for title: String in pins:
			var d:=destination.distance_to(pins[title])
			if d<nearest:
				caption=title
				nearest=d
		if node in [Geo.FORK,Geo.EAST_FORK]:
			if Geo.BRIDGE in route: caption="河谷石桥 · "+caption
			elif Geo.FORD in route: caption="石滩浅渡 · "+caption
		var dir:=node.direction_to(next)
		var turn:=angle_difference(yaw,atan2(-dir.x,-dir.y))
		var arrow: String="↑" if absf(turn)<PI*.25 else ("↶" if absf(turn)>PI*.77 else ("←" if turn>0 else "→"))
		return "%s  %s" % [arrow,caption]
	return ""
