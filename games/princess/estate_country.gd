extends RefCounted
## Cultivated plots and rural settlements on the atlas's western floodplain.

const Atlas := preload("res://games/princess/estate_atlas.gd")
const Plan := Atlas.COUNTRY
const Kit := preload("res://games/princess/estate_atlas_crossings.gd")
const Highland := preload("res://games/princess/estate_highlands.gd")
const Forest := preload("res://games/princess/estate_woodland.gd")
const Farmhouse := preload("res://games/princess/assets/atlas_country_farmhouse.glb")
const Cottage := preload("res://games/princess/assets/atlas_country_tall_cottage.glb")
const Shed := preload("res://games/princess/assets/atlas_country_open_shed.glb")
const Pear := preload("res://games/princess/assets/atlas_country_pear_blossom.glb")
const Wheat := preload("res://games/princess/assets/atlas_country_wheat.glb")
const Cabbage := preload("res://games/princess/assets/atlas_country_cabbage.glb")
const Pumpkins := preload("res://games/princess/assets/atlas_country_pumpkins.glb")
const Vineyard := preload("res://games/princess/assets/atlas_country_vine_row.glb")
const Hives := preload("res://games/princess/assets/atlas_country_hives.glb")
const Boat := preload("res://games/princess/assets/atlas_country_river_skiff.glb")
const Soil := preload("res://games/princess/assets/estate_country_soil.gdshader")
const Grain := preload("res://games/princess/assets/estate_country_grain.gdshader")
const Puddle := preload("res://games/princess/assets/estate_woodland_puddle.gdshader")

static var _pins := _places()
static var _bounds := Rect2(pixel(62,555),Vector2(554,344)*Atlas.METRES_PER_PIXEL)
static var _centers: Array[Vector2] = _clearings()
static var _lanes := {}
var _boats: Array[Node3D] = []
var _boat_levels := PackedFloat32Array()
var _boat_clock := 0.0
var _wheat := ShaderMaterial.new()
var _rice := ShaderMaterial.new()
var _district: Node3D
var _locations_loaded := {}
var _plots_loaded := {}
const STREAM_DISTANCE := 600.0
const CLEARING_RADIUS := 35.0

static func pixel(x: float,z: float) -> Vector2:
	return Atlas.to_world(Vector2(x,z))

static func _places() -> Dictionary:
	var result := {}
	for id in range(31,41): result[Atlas.source_point(id).name] = Atlas.position_of(id)
	return result

static func _clearings() -> Array[Vector2]:
	var centers: Array[Vector2] = []
	centers.assign(_places().values())
	for at: Array in Plan.data.plots: centers.append(pixel(at[2],at[3]))
	return centers

static func pins() -> Dictionary:
	return _pins.duplicate()

static func name_at(at: Vector2) -> String:
	if not _bounds.has_point(at): return ""
	for title: String in _pins:
		if at.distance_squared_to(_pins[title])<35.0*35.0: return title
	return ""

static func tended(at: Vector2) -> bool:
	if not _bounds.has_point(at): return false
	for center in _centers:
		if at.distance_squared_to(center)<CLEARING_RADIUS*CLEARING_RADIUS: return true
	return false

# A single atlas pixel is wider than an entire orchard. Keep the surveyed
# centre lines near villages so the dirt and the planting use the same verge.
static func _index_lanes() -> void:
	var paths := routes()
	for route: Dictionary in Atlas.ROUTES.data:
		var line: Array[Vector2] = []
		for p: Array in route.trace: line.append(pixel(p[0],p[1]))
		paths.append(line)
	for center: Vector2 in _pins.values():
		var edges := PackedVector2Array()
		for line: Array in paths:
			for i in range(1,line.size()):
				var nearest := Geometry2D.get_closest_point_to_segment(center,line[i-1],line[i])
				if nearest.distance_squared_to(center)>80.*80.: continue
				edges.append(line[i-1])
				edges.append(line[i])
		_lanes[center] = edges

static func road_weight(at: Vector2) -> float:
	var coarse := Atlas.road_at(at)
	if not _bounds.has_point(at): return coarse
	if _lanes.is_empty(): _index_lanes()
	for center: Vector2 in _lanes:
		var radius := center.distance_squared_to(at)
		if radius>=72.*72.: continue
		var edges: PackedVector2Array = _lanes[center]
		var distance := 8.0
		for i in range(0,edges.size(),2):
			var nearest := Geometry2D.get_closest_point_to_segment(at,edges[i],edges[i+1])
			distance = minf(distance,at.distance_to(nearest))
		var lane := 1.0-smoothstep(1.8,5.35,distance)
		return lerpf(lane,coarse,smoothstep(44.0,72.0,sqrt(radius)))
	return coarse

static func cultivated(at: Vector2) -> bool:
	if not _bounds.has_point(at): return false
	for plot: Array in Plan.data.plots:
		var size := Vector2(plot[4],plot[5])*Atlas.METRES_PER_PIXEL
		var delta := (at-pixel(plot[2],plot[3])).rotated(-float(plot[6])).abs()-size
		if maxf(delta.x,delta.y)<1.5: return true
	return false

static func routes() -> Array[Array]:
	var lines: Array[Array] = []
	for spec: Array in Plan.data.routes:
		var line: Array[Vector2] = []
		for row: Array in spec[2]: line.append(pixel(row[0],row[1]))
		lines.append(line)
	var dock: Array[Vector2] = []
	for row: Array in Plan.data.dock: dock.append(pixel(row[0],row[1]))
	lines.append(dock)
	return lines

func build(world, lazy := false) -> void:
	_district = Node3D.new()
	_district.name = "AtlasCountryside"
	world.outside.add_child(_district)
	_wheat.shader = Grain
	_wheat.set_shader_parameter("lower",Color("a49746"))
	_wheat.set_shader_parameter("upper",Color("ebc978"))
	_rice.shader = Grain
	_rice.set_shader_parameter("lower",Color("679753"))
	_rice.set_shader_parameter("upper",Color("a9bf5f"))
	for line: Array in routes():
		world.protected_paths.append({"line":line,"clearance":1.65,"reason":"请给田园步道和渡口留出通行空间"})
	if not lazy:
		for id in range(31,41): _build_location(world,id)
		for index in Plan.data.plots.size(): _build_plot(world,index)

func pending_near(point: Vector2) -> Array[Dictionary]:
	var jobs: Array[Dictionary] = []
	for id in range(31,41):
		if not _locations_loaded.has(id) and point.distance_to(Atlas.position_of(id)) <= STREAM_DISTANCE:
			jobs.append({"location":id})
	for index in Plan.data.plots.size():
		if _plots_loaded.has(index): continue
		var plot: Array = Plan.data.plots[index]
		var center := pixel(plot[2],plot[3])
		var reach := Vector2(plot[4],plot[5]).length()*Atlas.METRES_PER_PIXEL
		if point.distance_to(center) <= STREAM_DISTANCE+reach:
			jobs.append({"plot":index})
	return jobs

func load_job(world, job: Dictionary) -> void:
	if job.has("location"):
		_build_location(world,int(job.location))
	elif job.has("plot"):
		_build_plot(world,int(job.plot))

func _build_location(world,id: int) -> void:
	if _locations_loaded.has(id): return
	_locations_loaded[id] = true
	var root := _location_root(id)
	var at := Atlas.position_of(id)
	match id:
		31: _wheat_lane(world,root,at)
		32: _rice_terraces(world,root,at)
		33: _orchard(world,root,at)
		34: _pumpkin_cottage(world,root,at)
		35: _vine_hill(world,root,at)
		36: _hillside_village(world,root,at)
		37: _kitchen_gardens(world,root,at)
		38: _country_dock(world,root,at)
		39: _apiary(world,root,at)
		40: _rain_gate(world,root,at)
	var marker := at+_sign_offset(id)
	if Atlas.water_kind(marker)!=Atlas.WATER_NONE: marker = at+Vector2(-5.3,4.1)
	_sign(world,root,Atlas.source_point(id).name,marker)
	_hedges(world,root,id,at)

func _build_plot(world,index: int) -> void:
	if _plots_loaded.has(index): return
	_plots_loaded[index] = true
	var plot: Array = Plan.data.plots[index]
	_field(world,_location_root(int(plot[0])),plot)

func _location_root(id: int) -> Node3D:
	var root := _district.get_node_or_null("Country%d" % id) as Node3D
	if root == null:
		root = Node3D.new()
		root.name = "Country%d" % id
		_district.add_child(root)
	return root

func step(delta: float,observer: Vector3) -> void:
	_boat_clock += delta
	for i in _boats.size():
		var boat := _boats[i]
		if boat.global_position.distance_squared_to(observer)>180.0*180.0: continue
		boat.position.y = _boat_levels[i]+sin(_boat_clock*1.14+i*1.76)*.045
		boat.rotation.z = sin(_boat_clock*.94+i*2.10)*.026
		boat.rotation.x = cos(_boat_clock*.89-i*1.11)*.016

func _sign_offset(id: int) -> Vector2:
	return [Vector2(1.8,-5.9),Vector2(-4.8,2.55),Vector2(1.2,4.15),Vector2(-3.78,-4.75),Vector2(3.6,-2.35),
		Vector2(1.75,4.45),Vector2(-7.32,3.73),Vector2(-4.24,3.33),Vector2(3.59,3.94),Vector2(-4.17,-4.29)][id-31]

func _sign(world,root: Node3D,title: String,at: Vector2) -> void:
	var base: Vector3 = world.ground(at)
	world.Landmark.place(root,Highland.Mark,base,.26,.88)
	var text: Label3D = world._placard(root,title,base+Vector3.UP*2.56,Color("fff1d0"),37.0)
	text.pixel_size = .0067

func _wheat_lane(world,root: Node3D,at: Vector2) -> void:
	_house(world,root,Farmhouse,at+Vector2(17.8,-15.69),.31,1.01)
	var rails: Array[Transform3D] = []
	_fence(world,root,rails,at+Vector2(-27.8,-12.8),at+Vector2(-11.3,-6.1),.83)
	_fence(world,root,rails,at+Vector2(7.3,8.1),at+Vector2(29.1,12.5),.83)
	Kit._batch(world,root,Kit.TimberRail,"WheatFieldFences",rails,430.0)
	_lane_lamp(world,root,at+Vector2(-6.9,5.7),-.62)

func _rice_terraces(world,root: Node3D,at: Vector2) -> void:
	_house(world,root,Shed,at+Vector2(-11.0,-11.1),-.14,1.15)
	for plot: Array in Plan.data.plots:
		if int(plot[0])!=32: continue
		var center := pixel(plot[2],plot[3])
		var angle: float = plot[6]
		var lateral := Vector2.from_angle(angle)
		var down := lateral.orthogonal()
		var lower := center-lateral*(float(plot[4])*Atlas.METRES_PER_PIXEL*.73)
		var full := float(plot[5])*Atlas.METRES_PER_PIXEL*.89
		_retain(world,root,lower-down*full,lower+down*full,lateral,"TerraceWall",float(plot[7])+.11)
	var bank := pixel(366.2,662)
	_retain(world,root,bank+Vector2(.3,-11.4),bank+Vector2(-5.2,9.2),Vector2.LEFT,"StoneIrrigationCut")
	_lane_lamp(world,root,at+Vector2(2.9,5.21),.81)

func _orchard(world,root: Node3D,at: Vector2) -> void:
	var pears: Array[Transform3D] = []
	for row in 6:
		for col in 8:
			var offset := Vector2((col-3.5)*6.4+sin(col*4.2+row)*1.4,(row-2.5)*7.0+cos(row*1.4+col)*1.78)
			var point := at+offset.rotated(.36)
			var arrival := Geometry2D.get_closest_point_to_segment(point,at,pixel(207,817))
			var lane := Geometry2D.get_closest_point_to_segment(point,at,pixel(213,828))
			if minf(point.distance_squared_to(arrival),point.distance_squared_to(lane))<5.6*5.6: continue
			if not _clear_ground(world,point,.72) or _near_building(world,point): continue
			var base: Vector3 = world.ground(point)
			var size := .84+float((col*7+row)%8)*.076
			pears.append(_stance(base-Vector3.UP*.07,float(col)+float(row)*1.1,Vector3.ONE*size))
	Kit._batch(world,root,Pear,"FloweringPearRows",pears,410.0)
	_house(world,root,Shed,at+Vector2(-20.1,9.12),.41,.88)
	var rail: Array[Transform3D] = []
	_fence(world,root,rail,at+Vector2(-5.1,13.4),at+Vector2(20.3,17.8),.89)
	Kit._batch(world,root,Kit.TimberRail,"OrchardCedarFence",rail,400.0)
	_lane_lamp(world,root,at+Vector2(4.9,-5.3),1.21)

func _pumpkin_cottage(world,root: Node3D,at: Vector2) -> void:
	_house(world,root,Farmhouse,at+Vector2(13.8,-10.4),-.40,1.15)
	_house(world,root,Shed,at+Vector2(-12.95,10.7),2.14,.81)
	_lane_lamp(world,root,at+Vector2(3.1,-6.73),1.36)
	var edging: Array[Transform3D] = []
	_fence(world,root,edging,at+Vector2(5.8,11.6),at+Vector2(22.2,10.5),.81)
	Kit._batch(world,root,Kit.TimberRail,"PumpkinGardenEdging",edging,330.0)

func _vine_hill(world,root: Node3D,at: Vector2) -> void:
	_house(world,root,Shed,at+Vector2(-8.8,11.6),1.88,1.05)
	for plot: Array in Plan.data.plots:
		if int(plot[0])!=35: continue
		var center := pixel(plot[2],plot[3])
		var dir := Vector2.from_angle(plot[6])
		var edge := center+dir.orthogonal()*(float(plot[5])*Atlas.METRES_PER_PIXEL*.83)
		var half := float(plot[4])*Atlas.METRES_PER_PIXEL*.93
		_retain(world,root,edge-dir*half,edge+dir*half,-dir.orthogonal(),"VineRetainingCourse")
	_lane_lamp(world,root,at+Vector2(-3.3,5.5),.23)

func _hillside_village(world,root: Node3D,at: Vector2) -> void:
	for lot: Array in [[-14.4,-4.0,1.02,1.03,Cottage],[-13.1,13.3,-.40,.90,Farmhouse],
		[13.95,-9.7,-.61,.96,Cottage],[26.9,-16.92,-1.05,.94,Farmhouse],[-25.0,3.77,.10,.73,Shed]]:
		_house(world,root,lot[4],at+Vector2(lot[0],lot[1]),lot[2],lot[3])
	var rails: Array[Transform3D] = []
	_fence(world,root,rails,at+Vector2(6.3,8.2),at+Vector2(24.7,13.8),.89)
	_fence(world,root,rails,at+Vector2(-23.0,12.9),at+Vector2(-6.1,11.5),.89)
	Kit._batch(world,root,Kit.TimberRail,"VillageGardenRails",rails,340.0)
	_lane_lamp(world,root,at+Vector2(7.1,5.4),1.72)

func _kitchen_gardens(world,root: Node3D,at: Vector2) -> void:
	_house(world,root,Shed,at+Vector2(-14.6,-5.4),.76,.88)
	var canal := at+Vector2(5.77,-3.4)
	_retain(world,root,canal+Vector2(-1.5,-5.8),canal+Vector2(7.5,-12.0),Vector2.UP,"GardenStoneCut")
	_lane_lamp(world,root,at+Vector2(6.8,5.2),-.50)

func _apiary(world,root: Node3D,at: Vector2) -> void:
	var yard := at+Vector2(11.4,-10.9)
	_house(world,root,Shed,yard+Vector2(1.9,-5.4),-.44,.94)
	for i in 3:
		world.Landmark.place(root,Hives,world.ground(yard+Vector2(-4.62+i*5.2,2.2+i*.64)),.21,1.04)
	var walls: Array[Transform3D] = []
	for line: Array in [[Vector2(-6.4,7.6),Vector2(-6.4,-8.3)],[Vector2(-6.4,-8.3),Vector2(10.0,-8.3)],
		[Vector2(10.0,-8.3),Vector2(10.0,7.6)],[Vector2(-6.4,7.6),Vector2(-2.8,7.6)],[Vector2(2.8,7.6),Vector2(10.0,7.6)]]:
		var a: Vector2 = yard+line[0]
		var b: Vector2 = yard+line[1]
		Highland._fence(world,root,walls,a,b,maxi(1,roundi(a.distance_to(b)/3.05)),.87)
	Kit._batch(world,root,Highland.Parapet,"ApiaryGardenWall",walls,390.0)
	_lane_lamp(world,root,at+Vector2(5.4,-5.7),.15)

func _rain_gate(world,root: Node3D,at: Vector2) -> void:
	_house(world,root,Cottage,at+Vector2(-8.1,-9.5),-.33,1.18)
	_house(world,root,Farmhouse,at+Vector2(10.7,10.1),2.84,1.18)
	_house(world,root,Shed,at+Vector2(19.6,-15.56),-.17,.90)
	_gate_paving(world,root,at)
	var wet := ShaderMaterial.new()
	wet.shader = Puddle
	wet.set_shader_parameter("daylight",world.lighting.sky_material.get_shader_parameter("daylight"))
	world.lighting.water_materials.append(wet)
	for i in 3:
		var p := at+Vector2(-8.4+i*8.6,1.8+i%2*1.26)
		world.woodland._puddle(world,root,p,Vector2(1.21,1.0),wet)
	_lane_lamp(world,root,at+Vector2(3.0,-5.3),.44)

func _gate_paving(world,root: Node3D,at: Vector2) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base: Vector3 = world.ground(at)
	for strip in 30:
		for col in 8:
			for corner in [0,1,2,1,3,2]:
				var u := float(strip+corner%2)/30.0
				var v := float(col+(corner>>1))/8.0
				var length := (u-.5)*33.0
				var span := lerpf(2.09,4.05,sin(u*PI))
				var position := at+Vector2(length,(v*2.0-1.0)*span+sin(length*.11)*.43)
				tool.set_uv(Vector2(length,(v*2.0-1.0)*span)*.84)
				tool.add_vertex(world.ground(position)-base+Vector3.UP*.092)
	tool.generate_normals()
	var street := MeshInstance3D.new()
	street.name = "VillageGateFlagstones"
	street.mesh = tool.commit()
	street.position = base
	street.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	street.material_override = Kit._deck_paint(true)
	root.add_child(street)

func _country_dock(world,root: Node3D,at: Vector2) -> void:
	_house(world,root,Shed,at+Vector2(-13.75,1.72),-.52,1.06)
	var dock := Atlas.Crossing.new()
	dock.title = "乡野渡口"
	dock.half_width = Atlas.COUNTRY_DOCK_WIDTH
	dock.grade = Atlas.country_dock_grade()
	var pier := Node3D.new()
	pier.name = "CountryPier"
	pier.position = dock.grade[0]
	root.add_child(pier)
	var boards := MeshInstance3D.new()
	var span := Kit._field_approaches(world,dock,true)
	boards.mesh = Kit._deck_mesh(pier.position,span,false)
	boards.material_override = Kit._deck_paint(false)
	boards.position.y = .086
	pier.add_child(boards)
	var deck := StaticBody3D.new()
	deck.name = "CountryPierDeck"
	var collision := CollisionShape3D.new()
	var shape := Kit._deck_mesh(pier.position,span,true).create_trimesh_shape()
	shape.backface_collision = true
	collision.shape = shape
	deck.add_child(collision)
	pier.add_child(deck)
	Kit._kit(world,pier,dock)
	var last := dock.grade[-1]
	world.solid(pier,last-pier.position+Vector3.UP*.41,Vector3(dock.half_width*1.96,.89,.27))
	var railing: Array[Transform3D] = [_stance(last-pier.position,0.0,Vector3(dock.half_width*.65,1.0,1.0))]
	Kit._batch(world,pier,Kit.TimberRail,"MooringEndRail",railing,310.0)
	for i in 2:
		var water_position := Vector2(last.x+(3.55 if i==0 else -3.76),last.z+(2.94 if i==0 else -2.46))
		var y := Atlas.water_level(water_position)
		var hull: Node3D = world.Landmark.place(root,Boat,Vector3(water_position.x,y-.13,water_position.y),-.12+i*.31,1.00-i*.09)
		hull.name = "MooringSkiff%d" % i
		_boats.append(hull)
		_boat_levels.append(hull.position.y)
	_lane_lamp(world,root,at+Vector2(2.1,-3.36),2.20)

func _field(world,root: Node3D,plot: Array) -> void:
	var species: String = plot[1]
	var at := pixel(plot[2],plot[3])
	var size := Vector2(plot[4],plot[5])*Atlas.METRES_PER_PIXEL
	var theta: float = plot[6]
	var rows := int(plot[8])
	var count := int(plot[9])
	var along_x := species=="vine"
	var distribution := Vector2(size.y,size.x) if along_x else size
	_soil(world,root,at,size,theta,rows,species=="rice",along_x)
	var plants: Array[Transform3D] = []
	for row in rows:
		for index in count:
			var across := lerpf(-distribution.x*.84,distribution.x*.84,(float(row)+.5)/rows)
			var run := lerpf(-distribution.y*.86,distribution.y*.86,(float(index)+.5)/count)
			var wobble := Vector2(sin(row*13.9+index*9.4)*.14,cos(row*5.3+index*12.16)*.17)
			var offset := Vector2(run,across) if along_x else Vector2(across,run)
			var location := at+(offset+wobble).rotated(theta)
			if not _clear_ground(world,location,.73): continue
			var h: Vector3 = world.ground(location)
			var scale := .76+float((19*row+13*index)%13)*.031
			var angle := theta+sin(float(row*3+index)*2.2)*.3 if species=="vine" else (float(row*4+index)*2.399963)
			var extent := Vector3.ONE*scale
			if species=="rice": extent *= Vector3(1.10,.63,1.1)
			plants.append(_stance(h-Vector3.UP*.015,-angle,extent))
	var asset: PackedScene = {"wheat":Wheat,"rice":Wheat,"greens":Cabbage,"pumpkin":Pumpkins,"vine":Vineyard}[species]
	var name := "%sCrop%d" % [species.capitalize(),root.get_child_count()]
	Kit._batch(world,root,asset,name,plants,225.0 if species in ["rice","wheat"] else 295.0)
	var view := root.get_node_or_null(name) as MultiMeshInstance3D
	if view and species in ["rice","wheat"]:
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		view.material_override = _rice if species=="rice" else _wheat

func _soil(world,root: Node3D,at: Vector2,size: Vector2,rotation: float,rows: int,rice: bool,along_x: bool) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var anchor: Vector3 = world.ground(at)
	var grid := Vector2i((size*1.22).ceil()).max(Vector2i(5,5))
	# Adjacent triangles share corners. Sample the terrain once per corner so
	# large fields retain their detail without recalculating each vertex six times.
	var vertices := PackedVector3Array()
	vertices.resize((grid.x+1)*(grid.y+1))
	for row in grid.y+1:
		for col in grid.x+1:
			var uv := Vector2(float(col)/grid.x,float(row)/grid.y)
			var point := at+((uv*2.0-Vector2.ONE)*size).rotated(rotation)
			vertices[row*(grid.x+1)+col] = world.ground(point)-anchor+Vector3.UP*.085
	for row in grid.y:
		for col in grid.x:
			for corner in [0,1,2,1,3,2]:
				var x: int = col+corner%2
				var y: int = row+(corner>>1)
				var uv := Vector2(float(x)/grid.x,float(y)/grid.y)
				tool.set_uv(uv)
				tool.add_vertex(vertices[y*(grid.x+1)+x])
	tool.generate_normals()
	var ground := MeshInstance3D.new()
	ground.name = "CultivatedFurrows"
	ground.mesh = tool.commit()
	ground.position = anchor
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ground.visibility_range_end = 395.0
	var material := ShaderMaterial.new()
	material.shader = Soil
	material.set_shader_parameter("rows",float(rows))
	material.set_shader_parameter("flooded",.75 if rice else .0)
	material.set_shader_parameter("furrows_across",along_x)
	material.set_shader_parameter("soil_tint",Color("927754") if rice else Color("947654"))
	ground.material_override = material
	root.add_child(ground)

func _retain(world,root: Node3D,a: Vector2,b: Vector2,bank: Vector2,title: String,crest := NAN) -> void:
	var count := maxi(1,roundi(a.distance_to(b)/2.96))
	var rails: Array[Transform3D] = []
	for i in count:
		var start := a.lerp(b,float(i)/count)
		var end := a.lerp(b,float(i+1)/count)
		var h0: Vector3 = world.ground(start+bank*.87)
		var h1: Vector3 = world.ground(end+bank*.87)
		var bottom := (world.ground((start+end)*.5-bank*1.30) as Vector3).y
		if is_finite(crest):
			h0.y = crest
			h1.y = crest
			bottom = minf(bottom,crest-1.55)
		var y := maxf(.72,(h0.y+h1.y)*.5-bottom+.28)
		var first := Vector3(start.x,h0.y-y+.08,start.y)
		var last := Vector3(end.x,h1.y-y+.08,end.y)
		var course := Kit._module(first,last,3.0)
		course.basis.y *= y/.94
		rails.append(course)
	Kit._batch(world,root,Highland.Parapet,"%s%d" % [title,root.get_child_count()],rails,343.0)

func _house(world,root: Node3D,asset: PackedScene,at: Vector2,yaw: float,scale: float) -> void:
	var home: Node3D = world.Landmark.place(root,asset,world.ground(at)-Vector3.UP*.085,yaw,scale)
	home.name = "CountryOpenShed" if asset==Shed else "VillageCottage"
	world._finish_stone(home,true)
	world.lighting.register_lantern(home)
	if asset==Shed:
		world.solid(home,Vector3(0,1.33,-2.15),Vector3(7.4,2.78,.60))
		world.solid(home,Vector3(-3.59,1.33,0),Vector3(.53,2.78,4.35))
		for x in [-3.59,-1.14,1.26,3.56]: world.solid(home,Vector3(x,1.50,2.14),Vector3(.29,2.99,.31))
	else:
		var tall := asset==Cottage
		world.solid(home,Vector3(0,1.99,0),Vector3(8.85 if tall else 10.5,4.15,6.08 if tall else 5.69))

func _hedges(world,root: Node3D,id: int,at: Vector2) -> void:
	var grass: Array[Transform3D] = []
	var blooms: Array[Transform3D] = []
	var rocks: Array[Transform3D] = []
	var seedling := RandomNumberGenerator.new()
	seedling.seed = 89199+id*3331
	# Keep the existing seeded planting, then fill the verge up to the first
	# streamed meadow cells at the same density as the inner 31 m.
	const INNER := 31.0
	const INNER_COUNT := 250
	var count := ceili(INNER_COUNT*CLEARING_RADIUS*CLEARING_RADIUS/(INNER*INNER))
	for i in count:
		var theta := seedling.randf_range(0,TAU)
		var radius := sqrt(seedling.randf())*INNER if i<INNER_COUNT else sqrt(seedling.randf_range(INNER*INNER,CLEARING_RADIUS*CLEARING_RADIUS))
		var point := at+Vector2.from_angle(theta)*radius
		if not _clear_ground(world,point,.67): continue
		var scale := .67+seedling.randf()*.79
		if _near_building(world,point): continue
		var base: Vector3 = world.ground(point)
		if i%29==0:
			rocks.append(_stance(base-Vector3.UP*.08,theta,Vector3(1.19,.53,1.0)*scale))
		elif i%3==0:
			blooms.append(_stance(base,theta,Vector3.ONE*scale))
		else:
			grass.append(_stance(base,theta,Vector3(1.15,1.11,1.16)*scale))
	world.Field.batch(root,world.Field.Model.GRASS,grass,id%3,144.0)
	world.Field.batch(root,world.Field.Model.FLOWERS,blooms,2 if id==39 else 0,153.0)
	world.Field.batch(root,world.Field.Model.STONES,rocks,1,168.0)

func _near_building(world,point: Vector2) -> bool:
	for pad: Dictionary in world.Geo.Foundations.nearby(point):
		var local := (point-Vector2(pad.center)).rotated(float(pad.yaw)).abs()-Vector2(pad.half)
		if maxf(local.x,local.y)<.65: return true
	return false

func _fence(world,root: Node3D,rails: Array[Transform3D],a: Vector2,b: Vector2,height: float) -> void:
	Highland._fence(world,root,rails,a,b,maxi(2,roundi(a.distance_to(b)/3.02)),height)

func _lane_lamp(world,root: Node3D,at: Vector2,yaw: float) -> void:
	if not _clear_ground(world,at,.73): return
	var lamp: Node3D = world.Landmark.place(root,Forest.Lantern,world.ground(at),yaw,1.01)
	world.lighting.register_lantern(lamp)
	(lamp.get_node("LanternSocket") as Node3D).position = Vector3(.83,2.06,0)
	world._fixed_lamps.append(at)

func _stance(at: Vector3,yaw: float,scale: Vector3) -> Transform3D:
	return Transform3D(Basis(Vector3.UP,yaw).scaled(scale),at)

func _clear_ground(world,at: Vector2,min_y: float) -> bool:
	return road_weight(at)<.20 and Atlas.water_kind(at)==Atlas.WATER_NONE and world.Geo.floor_normal(at).y>min_y
