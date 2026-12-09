extends RefCounted
## Shared river survey, footpaths and the mill district above the floodplain.

const Atlas := preload("res://games/princess/estate_atlas.gd")
const Plan := preload("res://games/princess/assets/estate_river_plan.json")
const Kit := preload("res://games/princess/estate_atlas_crossings.gd")
const Uplands := preload("res://games/princess/estate_highlands.gd")
const Mill := preload("res://games/princess/assets/atlas_riverside_mill.glb")
const Wheel := preload("res://games/princess/assets/atlas_riverside_wheel.glb")
const Shelter := preload("res://games/princess/assets/atlas_riverside_lookout.glb")
const Current := preload("res://games/princess/assets/estate_river_current.gdshader")
const Oak := preload("res://games/princess/assets/lakeside_round_oak.glb")

static var _pins := _places()
var wheel: Node3D
var _water := ShaderMaterial.new()

static func pixel(x: float,z: float) -> Vector2:
	return Atlas.to_world(Vector2(x,z))

static func _places() -> Dictionary:
	var result := {}
	for id in [11,17,101]: result[Atlas.source_point(id).name] = Atlas.position_of(id)
	return result

static func pins() -> Dictionary:
	return _pins.duplicate()

static func name_at(at: Vector2) -> String:
	for title: String in _pins:
		if at.distance_squared_to(_pins[title])<35.0*35.0: return title
	return ""

func build(world) -> void:
	var root := Node3D.new()
	root.name = "AtlasUpperRiver"
	world.outside.add_child(root)
	_water.shader = Current
	Atlas.bind_water_field(_water)
	var start := pixel(473,281.0)
	var end := pixel(564,348.0)
	var surveyed := Vector4(start.x,start.y,end.x,end.y)
	_water.set_shader_parameter("surveyed_river",surveyed)
	_water.set_shader_parameter("daylight",world.lighting.sky_material.get_shader_parameter("daylight"))
	world.stream.atlas_water.set_shader_parameter("surveyed_river",surveyed)
	var cliff := pixel(529,306)
	world.stream.ground_material.set_shader_parameter("river_cliffs",Vector4(cliff.x,cliff.y,164.0,153.0))
	world.lighting.water_materials.append(_water)
	_mill(world,root)
	_lookout(world,root)
	var drops := PackedInt32Array(Plan.data.drops)
	for index in range(1,11):
		var waterfall := drops.has(index)
		var title := ("Waterfall%d" if waterfall else "FlowingReach%d") % index
		_channel_surface(root,index,waterfall,title)
	for index: int in drops:
		var head: Array = Plan.data.upper[index]
		var foot: Array = Plan.data.upper[index+1]
		var departure := pixel(foot[0],foot[1])
		var flow := (departure-pixel(head[0],head[1])).normalized()
		_foam(root,departure+flow*6.4,flow,Vector2(foot[3]*2.95,11.8),"CascadeBasin%d" % index)
	var water := pixel(532,422)
	var rapid := Vector2(.94,.35).normalized()
	for i in 6:
		var at := water+Vector2(-13+i*7.2,-13+i*4.35)
		_foam(root,at,rapid,Vector2(5.8+i%3,5.6),"BridgeRapids%d" % i)
	_river_stones(world,root)
	_oaks(world,root)
	for point: Vector2 in [pixel(516,315),pixel(545,426),pixel(488,543)]:
		Uplands._slope_plants(world,root,point,"RiversideVerge%d" % int(point.y),28.0)
	for sign: Array in [["秋色山道 · 瀑布观景台",499,420,Vector2(-3.8,-1.6)],
		["河畔水磨 · 雨檐村口",497,467,Vector2(-3.9,.4)],["瀑布观景台 · 高坡村",548,334,Vector2(4.4,-2.0)]]:
		_waymark(world,root,sign[0],pixel(sign[1],sign[2])+sign[3],.3)

func step(delta: float,observer: Vector3) -> void:
	if is_instance_valid(wheel) and wheel.global_position.distance_squared_to(observer)<180.0*180.0:
		wheel.rotation.x = fposmod(wheel.rotation.x+delta*.56,TAU)

func _mill(world,root: Node3D) -> void:
	var lot: Array = Plan.data.mill
	var at := pixel(lot[0],lot[1])
	var base := Vector3(at.x,lot[2]-.09,at.y)
	var house: Node3D = world.Landmark.place(root,Mill,base)
	house.name = "RiverMill"
	world._finish_stone(house)
	world.lighting.bind_windows(house)
	world.solid(house,Vector3(0,1.39,0),Vector3(10.66,3.0,6.03))
	for x in [1.37,3.27,5.18]: world.solid(house,Vector3(x,1.30,-5.56),Vector3(.50,2.66,.50))
	_footing(world,root,base,Vector2(10.8,6.25))
	var rotor_offset := Vector3(-7.53,.56,-.4)
	var rotor := Node3D.new()
	rotor.name = "WaterwheelAxis"
	rotor.position = base+rotor_offset
	root.add_child(rotor)
	wheel = world.Landmark.place(rotor,Wheel,Vector3.ZERO)
	var tail := Vector2(rotor.position.x-.18,rotor.position.z+2.63)
	_foam(root,tail,Vector2.DOWN,Vector2(2.2,4.22),"MillTailrace")
	var door := at+Vector2(-2.05,-5.15)
	var lamp: Vector3 = world.ground(door+Vector2(-1.92,-1.08))
	world._place_lantern(Vector2(lamp.x,lamp.z),true,lamp.y)
	world._placard(root,"河畔水磨",world.ground(door)+Vector3.UP*2.45,Color("ffe6bc"),33.0)
	var rails: Array[Transform3D] = []
	var edge := at+Vector2(6.1,-7.8)
	Uplands._fence(world,root,rails,edge,edge+Vector2(0,12.1),4,.81)
	Kit._batch(world,root,Kit.TimberRail,"MillYardFence",rails,220.0)

func _footing(world,root: Node3D,base: Vector3,size: Vector2) -> void:
	var stone := Uplands._weathered_stone(Color("9d9d87"),.22)
	var foot := MeshInstance3D.new()
	var form := BoxMesh.new()
	var floor_height := base.y-.65
	for x in [-size.x*.5,size.x*.5]:
		for z in [-size.y*.5,size.y*.5]:
			floor_height = minf(floor_height,(world.ground(Vector2(base.x+x,base.z+z)) as Vector3).y-.33)
	var height := base.y-floor_height
	form.size = Vector3(size.x,height,size.y)
	foot.mesh = form
	foot.position = base-Vector3.UP*height*.51
	foot.material_override = stone
	root.add_child(foot)

func _lookout(world,root: Node3D) -> void:
	var at := pixel(516,315)
	var pavilion_site := at+Vector2(-8.6,-1.15)
	var base: Vector3 = world.ground(pavilion_site)
	var shelter: Node3D = world.Landmark.place(root,Shelter,base,.16)
	shelter.name = "WaterfallLookout"
	for x in [-2.82,2.82]:
		for z in [-1.94,1.94]: world.solid(shelter,Vector3(x,1.44,z),Vector3(.58,2.85,.59))
	var platform := SurfaceTool.new()
	platform.begin(Mesh.PRIMITIVE_TRIANGLES)
	var corners: Array[Vector2] = []
	for i in 21:
		var direction := Vector2.from_angle(float(i)*TAU/20.0)
		corners.append(at+direction*Vector2(8.2,9.0))
	var panels: Array[Transform3D] = []
	for i in 20:
		_paver_triangle(world,platform,base,at,[at,at.lerp(corners[i],.2),at.lerp(corners[i+1],.2)])
		for ring in range(1,5):
			var inner := float(ring)*.2
			var outer := inner+.2
			var a := at.lerp(corners[i],inner)
			var b := at.lerp(corners[i],outer)
			var c := at.lerp(corners[i+1],inner)
			var d := at.lerp(corners[i+1],outer)
			_paver_triangle(world,platform,base,at,[a,b,c,b,d,c])
		if i in [0,1,2,16,17,18,19]: Uplands._fence(world,root,panels,corners[i],corners[i+1],1,.83)
	platform.generate_normals()
	var paving := MeshInstance3D.new()
	paving.name = "WaterfallTerracePaving"
	paving.position = base
	paving.mesh = platform.commit()
	paving.material_override = Kit._deck_paint(true)
	paving.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(paving)
	Kit._batch(world,root,Kit.StoneRail,"WaterfallParapet",panels,330.0)
	_waymark(world,root,"瀑布观景台",at+Vector2(-6.4,4.6),.05)
	world._place_lantern(at+Vector2(-5.65,-5.0),true)

func _paver_triangle(world,tool: SurfaceTool,base: Vector3,center: Vector2,points: Array) -> void:
	for at: Vector2 in points:
		tool.set_uv((at-center)*.86)
		tool.add_vertex(world.ground(at)-base+Vector3.UP*.12)

func _waymark(world,root: Node3D,title: String,at: Vector2,yaw: float) -> void:
	var floor: Vector3 = world.ground(at)
	world.Landmark.place(root,Uplands.Mark,floor,yaw,.92)
	world._placard(root,title,floor+Vector3.UP*2.67,Color("fff0ca"),30.0)

func _oaks(world,root: Node3D) -> void:
	var trees: Array[Transform3D] = []
	for section: Array in [[481,537,14.0],[491,548,15.0],[516,316,18.0],[506,421,18.0],[546,427,19.0]]:
		var center := pixel(section[0],section[1])
		for i in 18:
			var angle := i*2.399+float(section[0])*.33
			var at := center+Vector2.from_angle(angle)*(float(section[2])+float(i%7)*4.11)
			if Atlas.road_at(at)>.10 or Atlas.water_kind(at) or world.Geo.floor_normal(at).y<.79: continue
			var base: Vector3 = world.ground(at)
			var size := .91+.065*float(i%8)
			trees.append(Transform3D(Basis(Vector3.UP,angle).scaled(Vector3.ONE*size),base-Vector3.UP*.14))
	Kit._batch(world,root,Oak,"RiverbankOaks",trees,439.0)

func _river_stones(world,root: Node3D) -> void:
	var stones: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 918671
	for scene: Array in [[483.2,545.3,4.5,21.0,.72],[535.0,423.0,23.0,51.0,1.53],[534.3,301.5,27.0,36.0,2.32]]:
		var center := pixel(scene[0],scene[1])
		var reach := float(scene[3])
		var radius := float(scene[2])
		for i in 74:
			var direction := Vector2.from_angle(float(i)*2.399963)
			var point := center+direction*Vector2(radius+rng.randf_range(0,reach*.36),rng.randf_range(2.0,reach))
			if Atlas.road_at(point)>.17 or is_finite(Atlas.deck_at(point,1.9)): continue
			var floor: Vector3 = world.ground(point)
			var wet := Atlas.water_kind(point)==Atlas.WATER_RIVER
			var water := Atlas.water_level(point)
			var size := float(scene[4])*rng.randf_range(.78,1.91)
			if wet and floor.y<water-size*.83:
				if i%5!=0: continue
				size = minf(size*2.4,5.95)
				if floor.y<water-size*.82: continue
			var basis := Basis(Vector3.UP,rng.randf_range(-PI,PI)).scaled(Vector3(size*1.36,size*.82,size))
			stones.append(Transform3D(basis,floor-Vector3.UP*size*.06))
	world.Field.batch(root,world.Field.Model.STONES,stones,2,335.0)

func _channel_surface(root: Node3D,index: int,waterfall: bool,title: String) -> void:
	var head: Array = Plan.data.upper[index]
	var foot: Array = Plan.data.upper[index+1]
	var previous: Array = Plan.data.upper[index-1]
	var following: Array = Plan.data.upper[index+2]
	var start := pixel(head[0],head[1])
	var end := pixel(foot[0],foot[1])
	var entrance := pixel(previous[0],previous[1]).direction_to(end)
	var outlet := start.direction_to(pixel(following[0],following[1]))
	var span := start.distance_to(end)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var origin := Vector3(start.x,head[2],start.y)
	var segments := maxi(6,ceili(span/1.93))
	for row in segments:
		for col in 24:
			for corner in [0,1,2,1,3,2]:
				var u := float(col+(corner%2))/24.0
				var v := float(row+(corner>>1))/segments
				var part := (u-.5)*2.0
				var along := entrance.lerp(outlet,v).normalized()
				var cross := along.orthogonal()
				var crest := sin(v*PI)
				var center := start.lerp(end,v)+along*(crest*1.62 if waterfall else 0.0)
				var width := lerpf(head[3],foot[3],v)*Atlas.METRES_PER_PIXEL*1.03
				var variation := (sin(u*TAU*5.7)+.55*sin(u*TAU*13.5+v))*crest
				var at := center+cross*(part*width)+along*(variation if waterfall else 0.0)
				var height := lerpf(head[2]+.115,foot[2]+.115,v)
				tool.set_uv(Vector2(u,v))
				tool.set_uv2(Vector2(1.0 if waterfall else 2.0,0.0))
				tool.add_vertex(Vector3(at.x,height,at.y)-origin)
	_sheet(root,tool,origin,title)

func _foam(root: Node3D,at: Vector2,flow: Vector2,extent: Vector2,title: String) -> void:
	var level := Atlas.water_level(at)
	if Atlas.water_kind(at)!=Atlas.WATER_RIVER: return
	var origin := Vector3(at.x,level,at.y)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var across := flow.orthogonal()
	for row in 6:
		for col in 8:
			for corner in [0,1,2,1,3,2]:
				var uv := Vector2(float(col+(corner%2))/8.0,float(row+(corner>>1))/6.0)
				var local := (uv*2.0-Vector2.ONE)*extent
				var p := at+across*local.x+flow*local.y
				var y := Atlas.water_level(p) if Atlas.water_kind(p)==Atlas.WATER_RIVER else level
				tool.set_uv(uv)
				tool.set_uv2(Vector2.ZERO)
				tool.add_vertex(Vector3(p.x,y+.22,p.y)-origin)
	_sheet(root,tool,origin,title)

func _sheet(root: Node3D,tool: SurfaceTool,at: Vector3,title: String) -> void:
	var ribbons := MeshInstance3D.new()
	ribbons.name = title
	ribbons.mesh = tool.commit()
	ribbons.position = at
	ribbons.material_override = _water
	ribbons.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ribbons.visibility_range_end = 510.0
	root.add_child(ribbons)
