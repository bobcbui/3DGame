extends Node3D
## The house and its grounds share world coordinates with the streamed hunting reserve.

const Models := preload("res://engine/geometry/model_pipeline.gd")
const Trails := preload("res://games/princess/estate_trails.gd")
const Geo := preload("res://games/princess/estate_survey.gd")
const Scenery := preload("res://games/princess/estate_scenery.gd")
const VillageScene := preload("res://games/princess/estate_village_scene.gd")
const Stream := preload("res://games/princess/estate_stream.gd")
const Lakefront := preload("res://games/princess/estate_lakefront.gd")
const Field := preload("res://games/princess/estate_field.gd")
const Landmark := preload("res://games/princess/estate_landmark.gd")
const SparringPost := preload("res://games/princess/estate_sparring_post.gd")
const Target := preload("res://engine/world/training_plate.gd")
const CASTLE := preload("res://games/princess/assets/lakeside_castle.glb")
const GALLERY := preload("res://games/princess/assets/lakeside_gallery.glb")
const CHERRY := preload("res://games/princess/assets/lakeside_cherry.glb")
const DESK := preload("res://games/princess/assets/lakeside_desk.glb")
const COUCH := preload("res://games/princess/assets/lakeside_settee.glb")
const PLINTH := preload("res://games/princess/assets/lakeside_plinth.glb")
const Door := preload("res://games/princess/princess_door.gd")
const GATE_LEAF := preload("res://games/princess/assets/royal_gate_leaf.glb")
const ROOM_LEAF := preload("res://games/princess/assets/royal_room_door.glb")
const STABLE := preload("res://games/princess/assets/royal_stable.glb")
const CASTLE_SITE := Geo.CASTLE_ISLAND
const GATE := CASTLE_SITE-Vector2(0,6)
const STABLE_SITE := Vector2(16,-46)
const HORSE_SITE := Vector2(14,-42)
const SPAWN_SITE := CASTLE_SITE-Vector2(0,3.8)
const PLACE_LABEL_LAYER := 16
const ROAD_LAYER_STEP := .016
const ROAD_CLEARANCE_CELL := 16.0
const RANGE_SITE := Vector2(-33,30)
const SPARRING_SITE := RANGE_SITE+Vector2(7,-3)
const HUNT_SITE := Geo.CAMPS[0]
const RACE_SITE := Vector2(-42,-63)
const GARAGE := Vector2(-36,0)
const ARMORY := Vector2(36,0)
const MIRROR_SITE := CASTLE_SITE-Vector2(-15.35,3.55)
const MIRROR_APPROACH := MIRROR_SITE-Vector2(2,0)
const STAND := Vector2(36,-2)
const GUN_STAND := Vector2(32,-2)
const BLADE_STAND := Vector2(40,-2)
const FOUNTAIN := Vector2(0,28)
const DOCK := Vector2(0,76)
const AQUARIUM:=CASTLE_SITE-Vector2(4.8,-4.9)
const STUDY_PHOTO:=CASTLE_SITE-Vector2(-10.4,-5.76)
const STEWARD:=Vector2(8.5,13)
const STABLE_PATH := [Vector2(0,14),Vector2(21,12),Vector2(22,-26),HORSE_SITE]
const RANGE_PATH := [Vector2(0,17),Vector2(-17,18),RANGE_SITE]
const FIELD_LINK := [Vector2(-36,7),Vector2(-22,12),Vector2(0,14),Vector2(22,12),Vector2(36,7)]
const HUNT_PATH := [HORSE_SITE,Vector2(2,-60),Vector2(0,-220),Vector2(0,-406),Geo.GATE,HUNT_SITE]
const CART_ROAD := [Vector2(-36,7),Vector2(-46,12),Vector2(-45,41),Vector2(-29,55),Vector2(-11,66),Vector2(-1.5,69)]
const CART_SHORTCUT := [Vector2(-22,12),Vector2(-15,31),Vector2(-10,47),Vector2(-5,61),Vector2(-1.5,69)]
const RACE_PATH := [Vector2(-36,7),Vector2(-46,12),Vector2(-50,-27),RACE_SITE]
const RACE_POINTS := [RACE_SITE,Vector2(-40,-175),Vector2(-70,-446),Vector2(-190,-494),Vector2(-385,-475),
	Vector2(-474,-382),Vector2(-474,-170),Vector2(-373,-92),Vector2(-262,-155),Vector2(-146,-113)]
const ROOM_DOOR := Vector3(7.75,0,-1)
const ROOM_REST := CASTLE_SITE-Vector2(12,-3)
const HALL_EXIT := Vector3(0,0,6)
const HALL_FLOOR := Rect2(-7.75,-6,15.5,12)
const ROOM_FLOOR := Rect2(7.75,-6,7.9,12)
const WEST_FLOOR := Rect2(-15.65,-6,7.9,12)
const BOUNDS := Geo.BOUNDS
const JUMPS := [Vector2(29,-68),Vector2(38,-86),Vector2(28,-106)]
const PINS := {"湖畔城堡": GATE, "跑车收藏馆": GARAGE, "装备收藏馆": ARMORY,
	"私人赛车场": RACE_SITE, "马场": HORSE_SITE, "训练场": RANGE_SITE, "樱花庭院": FOUNTAIN,
	"河谷石桥": Geo.BRIDGE,"石滩浅渡": Geo.FORD,"游艇码头": DOCK, "岬角观景台": Geo.LAKE_OVERLOOK,
	"白石浅湾": Geo.LAKE_COVE, "漂游岛": Geo.YUNLAN_GATE,
	"风铃草原": HUNT_SITE, "深林河谷": Geo.CAMPS[1], "赤岩峡谷": Geo.CAMPS[2], "群峰巢穴": Geo.CAMPS[3], "白石崖": Geo.WHITE_CRAG}
const RangeRack := preload("res://games/princess/estate_practice_range.gd")
const Villa := preload("res://games/princess/villa_floors.gd")
const Courtyard := preload("res://games/princess/castle_courtyard.gd")
const AtlasCrossings := preload("res://games/princess/estate_atlas_crossings.gd")
const Highlands := preload("res://games/princess/estate_highlands.gd")
const Ruins := preload("res://games/princess/estate_ruins.gd")
const Riverside := preload("res://games/princess/estate_riverside.gd")
const Woodland := preload("res://games/princess/estate_woodland.gd")
const Country := preload("res://games/princess/estate_country.gd")
const Wetlands := preload("res://games/princess/estate_wetlands.gd")
const Coast := preload("res://games/princess/estate_coast.gd")
const Winter := preload("res://games/princess/estate_winter.gd")
const Frontier := preload("res://games/princess/estate_frontier.gd")
const HarborTown := preload("res://games/princess/estate_harbor_town.gd")
const Underground := preload("res://games/princess/estate_underground.gd")
const Clock := preload("res://games/princess/estate_clock.gd")
const Lighting := preload("res://games/princess/estate_lighting.gd")
const STREET_LAMP := preload("res://games/princess/assets/lakeside_lamp.glb")
const GARDEN_LAMP_HEIGHT := preload("res://scripts/landmark.gd").LANTERN_HEIGHT
const STONE_LAMP := preload("res://games/cultivation/assets/models/yunling_stone_lamp.glb")
var models := Models.new()
var clock := Clock.new()
var lighting: Lighting
var _fixed_lamps: Array[Vector2] = []
var trails := Trails.new()
var courtyard := Courtyard.new()
var port_town := HarborTown.new()
var caves := Underground.new()
var riverside := Riverside.new()
var woodland := Woodland.new()
var country := Country.new()
var coast := Coast.new()
var sparring_post: SparringPost
var outside := Node3D.new()
var inside := Node3D.new()
var stream: Stream
var _village_roots: Dictionary[Vector2,Node3D] = {}
var _village_check := Vector2.INF
var practice := RangeRack.new()
var targets: Array[Target] = []
var environment_node: WorldEnvironment
var outdoor_environment: Environment
var exterior_light: DirectionalLight3D
var castle_height: float
var gate_door: Door
var room_door: Door
var _gate_sign: Label3D
var _exit_sign: Label3D
var protected_paths: Array[Dictionary] = []
var road_surfaces: Array[Dictionary] = []
var road_segments: Array[Dictionary] = []
var road_segment_grid: Dictionary = {}
var _drivable_lines: Dictionary = {}

var doors: Dictionary[String,Door] = {}
var mirror: Node3D
var display: Node3D
var lake_material: ShaderMaterial
var shallows_material: ShaderMaterial
var _road_paint: ShaderMaterial
var _stone_finishes: Dictionary[Material,ShaderMaterial]
var _scenery := Scenery.new(country)

# Own both roots even when a staged load ends before the interior is built.
func _init() -> void:
	outside.name = "LakesideGrounds"
	inside.name = "LakesideResidence"
	add_child(outside)
	add_child(inside)


func build_landscape(warm := true) -> void:
	stream = Stream.new()
	outside.set_meta(Field.COVER,stream.cover)
	stream.name = "TerrainStream"
	outside.add_child(stream)
	if warm:
		stream.follow(SPAWN_SITE,true,true)
		stream.warm_landmarks([Geo.LAKE_OVERLOOK,Geo.LAKE_BRIDGE_WEST,Geo.LAKE_BRIDGE_EAST,Geo.CASTLE_ISLAND,
			Geo.CASTLE_ISLAND+Vector2(-32,32),Vector2(-350,417),Vector2(157,499)])
	lake_material = ShaderMaterial.new()
	lake_material.shader=preload("res://games/princess/assets/lakeside_water.gdshader")
	Lakefront.bind_water(lake_material)
	var bay := Geo.LAKE_COVE_WATER
	shallows_material = ShaderMaterial.new()
	shallows_material.shader=preload("res://games/princess/assets/lakeside_cove.gdshader")
	Lakefront.bind_water(shallows_material)
	shallows_material.set_shader_parameter("cove_bounds",Vector4(bay.position.x,bay.position.y,bay.end.x,bay.end.y))
	for material:ShaderMaterial in [lake_material,shallows_material]:
		# Draw the shelf after opaque swimmers but before the wake.
		material.render_priority=-4
		material.set_shader_parameter("painted_horizon",preload("res://games/cultivation/assets/yunling_horizon.png"))
	_build_light()
	var lake := Geo.Atlas.ORIGINAL_WATER
	for face: Rect2 in [
		Rect2(lake.position,Vector2(lake.size.x,bay.position.y-lake.position.y)),
		Rect2(lake.position.x,bay.position.y,bay.position.x-lake.position.x,bay.size.y),
		Rect2(bay.end.x,bay.position.y,lake.end.x-bay.end.x,bay.size.y),
		Rect2(lake.position.x,bay.end.y,lake.size.x,lake.end.y-bay.end.y),
		Geo.TARN.grow(10),
	]:
		_water_plane(face,lake_material)
	_water_plane(bay,shallows_material)

	_build_river()

func _water_plane(area: Rect2, material: ShaderMaterial) -> void:
	var water := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = area.size
	water.mesh = plane
	water.material_override = material
	water.position = Vector3(area.get_center().x,Geo.LAKE_LEVEL,area.get_center().y)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	outside.add_child(water)

func _build_river() -> void:
	var water := SurfaceTool.new()
	water.begin(Mesh.PRIMITIVE_TRIANGLES)
	var start_z := Geo.RIVER_MOUTH
	var end_z := Geo.RIVER_SOURCE
	var row_step := Geo.RIVER_SHORE_SAMPLE_STEP
	var row_count := ceili((end_z-start_z)/row_step)+1
	var river_left_widths := PackedFloat32Array()
	var river_right_widths := PackedFloat32Array()
	var river_centers := PackedFloat32Array()
	var river_levels := PackedFloat32Array()
	river_left_widths.resize(row_count)
	river_right_widths.resize(row_count)
	river_centers.resize(row_count)
	river_levels.resize(row_count)
	for row_index in row_count:
		var row := start_z+float(row_index)*row_step
		var bounds := Geo.river_surface_bounds(row)
		river_left_widths[row_index]=bounds.x
		river_right_widths[row_index]=bounds.y
		river_centers[row_index]=Geo.river_x(row)
		river_levels[row_index]=Geo.river_level(row)
	for z_index in row_count-1:
		for corner: Vector2i in [Vector2i(-1,0),Vector2i(1,0),Vector2i(-1,1),Vector2i(1,0),Vector2i(1,1),Vector2i(-1,1)]:
			var row_index := z_index+corner.y
			var row := start_z+float(row_index)*row_step
			var left_width := river_left_widths[row_index]
			var right_width := river_right_widths[row_index]
			water.set_uv(Vector2(left_width,right_width))
			var edge := -left_width if corner.x<0 else right_width
			water.add_vertex(Vector3(river_centers[row_index]+edge,river_levels[row_index],row))
	water.generate_normals()
	var channel := MeshInstance3D.new()
	channel.mesh = water.commit()
	channel.material_override = lake_material
	channel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	outside.add_child(channel)

func build_estate(lazy := false) -> void:
	castle_height = ground(CASTLE_SITE).y+.035
	var castle := Landmark.place(outside,CASTLE,castle_point(Vector3.ZERO),PI)
	castle.name = "LakesideCastle"
	_finish_stone(castle)
	for side: float in [-1.0,1.0]:
		var at := Villa.tower_site(side)
		var base := castle_point(Vector3(at.x,0,at.y))
		var tower := StaticBody3D.new()
		tower.position = base + Vector3.UP * 8.0
		var bounds := CylinderShape3D.new()
		bounds.height = 16.0
		bounds.radius = Villa.tower_radius*.91
		var shape := CollisionShape3D.new()
		shape.shape = bounds
		tower.add_child(shape)
		outside.add_child(tower)
	for site: Vector2 in [GARAGE,ARMORY]:
		_finish_stone(Landmark.place(outside,GALLERY,ground(site)))
		for side: float in [-1.,1.]:
			solid(outside,ground(site)+Vector3(side*6.4,2,0),Vector3(.28,4,12))
			solid(outside,ground(site)+Vector3(side*4.65,2,6),Vector3(3.5,4,.28))
		solid(outside,ground(site)+Vector3(0,2,-6),Vector3(13,4,.28))
	Landmark.place(outside,STABLE,ground(STABLE_SITE))
	Landmark.place(outside,preload("res://games/princess/assets/lakeside_fountain.glb"),ground(FOUNTAIN))
	_fountain_water()
	solid(outside,ground(FOUNTAIN)+Vector3.UP*.32,Vector3(4.5,.64,4.5))
	_drivable_lines.clear()
	_drivable_lines["stable"] = _path(STABLE_PATH,3.6)
	_path(RANGE_PATH,3.6)
	_drivable_lines["field"] = _path(FIELD_LINK,3.6)
	_drivable_lines["hunt"] = _path(HUNT_PATH,3.6)
	_drivable_lines["race_approach"] = _path(RACE_PATH,3.6)
	_path([Vector2(0,14),Vector2(0,15),Vector2(5,23),Vector2(5,31),Vector2(0,39),DOCK],3.6)
	_drivable_lines["cart"] = _path(CART_ROAD,5.4,"请保留码头货运道",Color("b4a17d"))
	_drivable_lines["shortcut"] = _path(CART_SHORTCUT,3.8,"请保留砂石便道",Color("b4a17d"))
	_drivable_lines["hunt_road"] = _path(Geo.HUNT_ROAD,5.6,"",Color("b4a17d"),.072)
	_path(race_curve(),9.0,"请给赛车场赛道留出通行空间",Color("575e65"))
	_build_race_markings()
	_build_range()
	_garden()
	Lakefront.build(self)
	AtlasCrossings.build(self)
	woodland.prepare(self)
	_prepare_districts(lazy)
	port_town.build(self)
	caves.build(self)
	trails.build(self)
	for label: String in PINS:
		var point: Vector2 = PINS[label]
		if label=="白石崖": point+=Vector2(-23,-11)
		var offset := Geo.YunlanTerrain.GATE_SIGN_OFFSET if label=="漂游岛" else Vector3(0,3.15,1)
		var placard := _placard(outside,label,ground(point)+offset,Color("fff0c9"),40.0)
		if label=="漂游岛": placard.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	for j in JUMPS:
		for sign_value: float in [-1.,1.]:
			_timber(ground(j)+Vector3(1.65*sign_value,.57,0),Vector3(.17,1.16,.19),Color("f0d9aa"))
		_timber(ground(j)+Vector3.UP*.53,Vector3(3.45,.14,.16),Color("bb6c55"))
		solid(outside,ground(j)+Vector3.UP*.30,Vector3(3.45,.59,.16))
	for i in Geo.CAMPS.size():
		var marker: Vector2 = Geo.CAMPS[i]
		Landmark.place(outside,PLINTH,ground(marker)+Vector3(2,0,0))
		_path([marker,marker+Vector2(0,-20)],2.6,"")
	_light_paths()
	stream.set_roads(road_segments)
	_meadow_details()
	for sign_value: float in [-1.,1.]:
		_timber(ground(Geo.GATE)+Vector3(3.3*sign_value,2.25,0),Vector3(.50,4.5,.55),Color("876443"))
	_timber(ground(Geo.GATE)+Vector3.UP*4.4,Vector3(8,.48,.74),Color("865c41"))
	display = Landmark.place(outside,PLINTH,ground(STAND))
	for stand: Vector2 in [GUN_STAND,BLADE_STAND]: Landmark.place(outside,PLINTH,ground(stand))
	for place: Array in [[STAND,"狩猎藏品"],[GUN_STAND,"法杖陈列"],[BLADE_STAND,"长剑陈列"]]:
		_placard(outside,place[1],ground(place[0])+Vector3(0,1.45,-.60),Color("ffe9bc"),10)
	_gate_sign = _placard(outside,"湖畔城堡",castle_point(Vector3(0,3.83,6.6)),Color("fff0c9"),32.0)

func _prepare_districts(lazy: bool) -> void:
	# One registration per builder, in construction order for a fully loaded world.
	_district(lazy, "highlands", [21,22,23,24,25,26,27,28,29,30,102,103], Highlands.build)
	_district(lazy, "ruins", range(51,61), Ruins.build)
	_district(lazy, "riverside", [11,12,101], riverside.build)
	_district(lazy, "woodland", range(1,11), woodland.build)
	country.build(self, lazy)
	_district(lazy, "wetlands", Wetlands.SITES, Wetlands.build)
	_district(lazy, "coast", Coast.SITES, coast.build)
	_district(lazy, "winter", range(81,91), Winter.build)
	_district(lazy, "frontier", range(91,101), Frontier.build, Frontier.Gondola.map_stations())


func _district(lazy: bool, key: String, ids: Array, build: Callable, extra := PackedVector2Array()) -> void:
	if lazy:
		_scenery.register(key, ids, build, extra)
	else:
		build.call(self)


func pending_scenery(point: Vector2) -> Array[Dictionary]:
	return _scenery.pending_near(point)


func load_scenery(job: Dictionary) -> void:
	_scenery.load_job(self, job)


func prepare_scenery(point: Vector2, progress := Callable()) -> void:
	_stream_villages(point)
	var jobs := pending_scenery(point)
	for index in jobs.size():
		load_scenery(jobs[index])
		if progress.is_valid():
			await progress.call(float(index + 1) / jobs.size())


func stream_scenery(point: Vector2, delta: float) -> void:
	_scenery.step(self, point, delta)
	if point.distance_squared_to(_village_check) > 10.*10.: _stream_villages(point)


func _stream_villages(point: Vector2) -> void:
	_village_check = point
	for village in Geo.world_plan.villages:
		var center: Vector2 = village.center
		var d := point.distance_squared_to(center)
		if _village_roots.has(center):
			if d > 345.*345.: _release_village(center)
		elif d < 290.*290.:
			var group := Node3D.new()
			group.name = village.name
			outside.add_child(group)
			_village_roots[center] = group
			VillageScene.build(self, group, village)


func _release_village(center: Vector2) -> void:
	var group := _village_roots[center]
	outside.remove_child(group)
	group.queue_free()
	_village_roots.erase(center)


func switch_world(value: int, point: Vector2) -> void:
	for center: Vector2 in _village_roots.keys(): _release_village(center)
	stream.reset_world()
	Geo.generate_world(value)
	_update_lane_join()
	stream.follow(point, true, true)
	_stream_villages(point)


func step_scenery(delta: float, observer: Vector3) -> void:
	courtyard.step(delta, observer)
	riverside.step(delta, observer)
	woodland.step(delta, observer, clock.hours())
	country.step(delta, observer)
	coast.step(delta, observer, lighting.lamp_strength)
	port_town.step(delta, observer)


func _fountain_water() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var radius := 2.15
	var sides := 64
	for i in sides:
		var a0 := TAU*float(i)/sides
		var a1 := TAU*float(i+1)/sides
		surface.add_vertex(Vector3.ZERO)
		surface.add_vertex(Vector3(cos(a1)*radius,0,sin(a1)*radius))
		surface.add_vertex(Vector3(cos(a0)*radius,0,sin(a0)*radius))
	surface.generate_normals()
	var water := MeshInstance3D.new()
	water.name = "FountainWater"
	water.mesh = surface.commit()
	water.material_override = lake_material
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.position = Vector3(FOUNTAIN.x,ground(FOUNTAIN).y+.485,FOUNTAIN.y)
	outside.add_child(water)

func _garden() -> void:
	var blooms: Array[Transform3D] = []
	for i in 24:
		var angle := TAU*i/24
		var spot := FOUNTAIN+Vector2(cos(angle)*10.0,sin(angle)*6.3)
		if absf(spot.x)>2.1:
			for n in 6:
				var p := spot+Vector2.from_angle(n)*.7
				blooms.append(Transform3D(Basis(Vector3.UP,angle),ground(p)))
	for x: float in [-23.,23.]:
		for z: float in [4.,23.,58.]:
			Landmark.place(outside,CHERRY,ground(Vector2(x,z)),x+z,.85+fmod(absf(z),3)*.09)
	var broadleaf: Array[Transform3D]=[]
	var pines: Array[Transform3D]=[]
	var willow_grove: Array[Transform3D]=[]
	var grove_rng := RandomNumberGenerator.new()
	grove_rng.seed = Geo.SEED + 6721
	var groves: Array[Vector2] = [Vector2(-118,-142),Vector2(-54,-174),Vector2(74,-164),Vector2(128,-116),
		Vector2(-143,-53),Vector2(132,-43),Vector2(-142,34),Vector2(112,62)]
	for grove_index in groves.size():
		var count := 9 if grove_index < 6 else 7
		var center: Vector2 = groves[grove_index]
		for i in count:
			var angle := TAU*float(i)/float(count)+grove_rng.randf_range(-.26,.26)
			var radius := sqrt(grove_rng.randf_range(.12,1.0))*23.0
			var point := center+Vector2.from_angle(angle)*radius
			if not _meadow_point_open(point): continue
			var size := grove_rng.randf_range(1.18,1.72)
			var placement := Transform3D(Basis(Vector3.UP,grove_rng.randf_range(0.0,TAU)).scaled(Vector3.ONE*size),ground(point)-Vector3.UP*.06)
			if grove_index==7 and i%3==0: willow_grove.append(placement)
			elif grove_index%3==1 and i%4!=0: pines.append(placement)
			else: broadleaf.append(placement)
	# Frame the estate footpaths without planting across the range, the
	# fountain axis or the approach to the stables. X, Z and relative height.
	for site: Vector3 in [
		Vector3(-17.8,37.6,1.10),Vector3(-21.4,41.1,.84),Vector3(-19.7,29.5,1.23),
		Vector3(-7.2,39.4,.95),Vector3(-9.3,33.0,.79),Vector3(-16.4,24.6,.92),
		Vector3(9.6,37.3,1.17),Vector3(14.5,41.8,.81),Vector3(16.7,27.3,1.14),
		Vector3(13.3,20.3,.84),Vector3(28.8,17.5,1.01),Vector3(-28.5,17.7,.94),
		Vector3(15.2,-12.0,1.06),Vector3(-16.2,-10.6,1.21),Vector3(17.1,-18.5,.87),
		Vector3(-13.7,-36.2,1.1),Vector3(29.7,-27.2,1.08),Vector3(-10.6,-50.0,1.26),
	]:
		var foot := Vector2(site.x,site.y)
		if not _meadow_point_open(foot): continue
		var frame := Basis(Vector3.UP,site.x*1.75).scaled(Vector3.ONE*site.z)
		broadleaf.append(Transform3D(frame,ground(foot)-Vector3.UP*.06))
	# Small staggered stands leave alternating open views on the long walk
	# to the hunting grounds instead of two uninterrupted rows.
	for row in 29:
		var side := -1.0 if row%2 else 1.0
		var center := Vector2(side*grove_rng.randf_range(5.3,8.5),-74.-row*16.+grove_rng.randf_range(-3.,3.))
		for j in grove_rng.randi_range(1,3):
			var foot := center+Vector2(side*j*4.5,j*grove_rng.randf_range(-4.,4.))
			if not _meadow_point_open(foot): continue
			var scale := grove_rng.randf_range(.83,1.42)
			var frame := Basis(Vector3.UP,grove_rng.randf()*TAU).scaled(Vector3.ONE*scale)
			broadleaf.append(Transform3D(frame,ground(foot)-Vector3.UP*.06))
	if not broadleaf.is_empty(): Field.batch(outside,Field.Model.BROADLEAF,broadleaf,1,270.0)
	if not pines.is_empty(): Field.batch(outside,Field.Model.PINE,pines,2,270.0)
	if not willow_grove.is_empty(): Field.batch(outside,Field.Model.WILLOW,willow_grove,1,270.0)
	Field.understory(outside,broadleaf+pines+willow_grove,Vector2.ZERO,_meadow_point_open)
	Field.batch(outside,Field.Model.FLOWERS,blooms,0,90)
	for x: float in [-1.,1.]:
		for z: float in [11.,19.,32.,44.,57.]:
			Landmark.place(outside,preload("res://games/princess/assets/lakeside_rosebed.glb"),ground(Vector2(x*(8+fmod(z,3)),z)),x*.22)
		for z: float in [13.,35.,55.]:
			_place_lantern(Vector2(x*5.7,z))
		for z: float in [49.,65.]:
			Landmark.place(outside,preload("res://games/princess/assets/lakeside_palm.glb"),ground(Vector2(x*(14+fmod(z,5)),z)),x*z,.94)
	for k in 44:
		_timber(Vector3(0,2.73,69+k*.48),Vector3(3.5,.23,.45),Color("ad8766"))
	for z in [70,76,82,88]:
		for x: float in [-1.6,1.6]:
			_timber(Vector3(x,.9,z),Vector3(.22,4.5,.22),Color("76533e"))
	solid(outside,Vector3(0,2.56,79.3),Vector3(3.52,.5,21.3))

func _place_lantern(point: Vector2, low := false, deck_y := NAN) -> void:
	for existing: Vector2 in _fixed_lamps:
		if existing.distance_squared_to(point)<6.6*6.6: return
	var base := ground(point)
	if is_finite(deck_y): base.y = deck_y
	var model := Landmark.place(outside, STONE_LAMP if low else STREET_LAMP, base, 0.0, 1.0 if low else 1.13)
	lighting.register_lantern(model, low)
	var height := GARDEN_LAMP_HEIGHT if low else 2.55
	solid(model, Vector3.UP * height * .5, Vector3(.29, height, .29))
	_fixed_lamps.append(point)

func _light_paths() -> void:
	for site: Vector2 in [GARAGE, ARMORY, HORSE_SITE, RACE_SITE]:
		_place_lantern(site + Vector2(-4.1, 8.0))
		_place_lantern(site + Vector2(4.1, 8.0))
	for side in [-1.0, 1.0]:
		_place_lantern(Geo.BRIDGE + Vector2(19.0, 4.8) * side)
	for site: Vector2 in [Vector2(-1.55,72), Vector2(1.55,80), Vector2(-1.55,88)]:
		_place_lantern(site, false, 2.845)
	for camp: Vector2 in Geo.CAMPS:
		_place_lantern(camp + Vector2(-3.3,-2.4), true)
		_place_lantern(camp + Vector2(3.6,-9), true)

func _meadow_details() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = Geo.SEED + 18473
	var grass_0: Array[Transform3D]=[]
	var grass_1: Array[Transform3D]=[]
	var grass_2: Array[Transform3D]=[]
	var flower_0: Array[Transform3D]=[]
	var flower_1: Array[Transform3D]=[]
	var flower_2: Array[Transform3D]=[]
	var stones_0: Array[Transform3D]=[]
	var stones_1: Array[Transform3D]=[]
	var area := Rect2(-62,-84,124,164)
	for i in 13500:
		var point := Vector2(rng.randf_range(area.position.x,area.end.x),rng.randf_range(area.position.y,area.end.y))
		if not _meadow_point_open(point): continue
		var scale := rng.randf_range(1.18,1.94)
		var item := Transform3D(Basis(Vector3.UP,rng.randf_range(0.0,TAU)).scaled(Vector3(scale,scale*rng.randf_range(.84,1.18),scale)),ground(point))
		var variant := rng.randi_range(0,2)
		if rng.randf()<.16:
			if variant==0: flower_0.append(item)
			elif variant==1: flower_1.append(item)
			else: flower_2.append(item)
		else:
			if variant==0: grass_0.append(item)
			elif variant==1: grass_1.append(item)
			else: grass_2.append(item)
	var patch_rng := RandomNumberGenerator.new()
	patch_rng.seed = Geo.SEED + 9389
	var bloom_patches: Array[Vector2] = [Vector2(-44,-101),Vector2(54,-95),Vector2(-100,-3),Vector2(105,-4),
		Vector2(-90,55),Vector2(95,62),Vector2(-185,-130),Vector2(170,-210)]
	for patch_index in bloom_patches.size():
		var patch_center: Vector2 = bloom_patches[patch_index]
		for i in 108:
			var point := patch_center+Vector2.from_angle(patch_rng.randf()*TAU)*sqrt(patch_rng.randf())*9.2
			if not _meadow_point_open(point): continue
			var variant := posmod(patch_index+i/26,3)
			var frame := Basis(Quaternion(Vector3.UP,Geo.floor_normal(point)))*Basis(Vector3.UP,patch_rng.randf()*TAU)
			var scale := patch_rng.randf_range(.94,1.48)
			var item := Transform3D(frame.scaled(Vector3.ONE*scale),ground(point)-Vector3.UP*.035)
			if variant==0: flower_0.append(item)
			elif variant==1: flower_1.append(item)
			else: flower_2.append(item)
	var stone_rng := RandomNumberGenerator.new()
	stone_rng.seed = Geo.SEED + 12659
	for i in 38:
		var point := Vector2(stone_rng.randf_range(area.position.x,area.end.x),stone_rng.randf_range(area.position.y,area.end.y))
		if not _meadow_point_open(point): continue
		var normal := Geo.floor_normal(point)
		if normal.y<.84: continue
		var size := stone_rng.randf_range(.52,.92)
		var item := Field.stone_placement(point,Geo.floor_at(point),normal,stone_rng.randf()*TAU,size)
		if stone_rng.randf()<.62: stones_0.append(item)
		else: stones_1.append(item)
	if not grass_0.is_empty(): Field.batch(outside,Field.Model.GRASS,grass_0,0,105.0)
	if not grass_1.is_empty(): Field.batch(outside,Field.Model.GRASS,grass_1,1,105.0)
	if not grass_2.is_empty(): Field.batch(outside,Field.Model.GRASS,grass_2,2,105.0)
	if not flower_0.is_empty(): Field.batch(outside,Field.Model.FLOWERS,flower_0,0,78.0)
	if not flower_1.is_empty(): Field.batch(outside,Field.Model.FLOWERS,flower_1,1,78.0)
	if not flower_2.is_empty(): Field.batch(outside,Field.Model.FLOWERS,flower_2,2,78.0)
	Field.understory(outside,stones_0+stones_1,Vector2.ZERO,_meadow_point_open)
	if not stones_0.is_empty(): Field.batch(outside,Field.Model.STONES,stones_0,0,92.0)
	if not stones_1.is_empty(): Field.batch(outside,Field.Model.STONES,stones_1,1,92.0)

func _meadow_point_open(point: Vector2, check_roads := true) -> bool:
	if not Geo.GROUNDS.has_point(point): return false
	for site: Vector2 in [GARAGE,ARMORY,STABLE_SITE,FOUNTAIN,RANGE_SITE,DOCK]:
		var clearance := 9.5 if site in [GARAGE,ARMORY,STABLE_SITE] else 8.0
		if point.distance_squared_to(site)<clearance*clearance: return false
	if check_roads:
		var cell := Vector2i(floori(point.x/ROAD_CLEARANCE_CELL),floori(point.y/ROAD_CLEARANCE_CELL))
		var nearby: Array = road_segment_grid.get(cell,[])
		for segment_id: int in nearby:
			var segment: Dictionary = road_segments[segment_id]
			if _road_point_segment_distance(point,segment.a,segment.b)<float(segment.clearance): return false
	for lamp: Vector2 in _fixed_lamps:
		if point.distance_squared_to(lamp)<2.3*2.3: return false
	return true

func _index_road_surface(line: Array, width: float, shoulder_width: float, layer: float) -> void:
	var clearance := width*.5+.35
	var mesh_reach := width*.5+shoulder_width+width*.06
	for i in range(1,line.size()):
		var a: Vector2 = line[i-1]
		var b: Vector2 = line[i]
		var bounds := Rect2(Vector2(minf(a.x,b.x),minf(a.y,b.y)),Vector2(absf(a.x-b.x),absf(a.y-b.y))).grow(mesh_reach)
		var first := Vector2i(floori(bounds.position.x/ROAD_CLEARANCE_CELL),floori(bounds.position.y/ROAD_CLEARANCE_CELL))
		var last := Vector2i(floori(bounds.end.x/ROAD_CLEARANCE_CELL),floori(bounds.end.y/ROAD_CLEARANCE_CELL))
		var segment_id := road_segments.size()
		road_segments.append({"a":a,"b":b,"clearance":clearance,"width":width,
			"shoulder_width":shoulder_width,"mesh_reach":mesh_reach,"layer":layer})
		for y in range(first.y,last.y+1):
			for x in range(first.x,last.x+1):
				var cell := Vector2i(x,y)
				var bucket: Array = road_segment_grid.get(cell,[])
				bucket.append(segment_id)
				road_segment_grid[cell]=bucket

func _timber(at: Vector3,extent: Vector3,color: Color) -> void:
	var part := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = extent
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.roughness = .86
	mesh.material = paint
	part.mesh = mesh
	part.position = at
	outside.add_child(part)

func build_interior() -> void:
	inside.position = castle_point(Vector3.ZERO)
	inside.rotation.y = PI
	solid(inside,Vector3(0,-.16,0),Vector3(31.2,.32,12))
	for x: float in [-15.6,15.6]: solid(inside,Vector3(x,2,0),Vector3(.25,4,12))
	Villa.split_back_wall(self,inside,Villa.level_y,0.0)
	for side: float in [-1.,1.]:
		solid(inside,Vector3(side*8.54,2,6),Vector3(14.25,4,.28))
		for span: Vector2 in [Vector2(-6,-2.12),Vector2(.12,6)]:
			solid(inside,Vector3(side*7.75,2,(span.x+span.y)*.5),Vector3(.26,4,span.y-span.x))
	gate_door = Door.new()
	gate_door.name = "CastleEntrance"
	gate_door.position = HALL_EXIT
	inside.add_child(gate_door)
	gate_door.add_leaf(GATE_LEAF,Vector3(-1.39,0,0),0,Vector3(1.38,3.57,.23),1.0)
	gate_door.add_leaf(GATE_LEAF,Vector3(1.39,0,0),PI,Vector3(1.38,3.57,.23),-1.0)
	doors["gate"] = gate_door
	Villa.add_collisions(self, inside)
	Villa.add_keep_collisions(self,inside)
	courtyard.build(self,inside)
	for elevation: float in [0.0,Villa.level_y]:
		for point: Vector2 in [Vector2(-10,-9.5),Vector2(10,-9.5),Vector2(-10,-18.5),Vector2(10,-18.5),Vector2(0,-14.0)]:
			_lamp(Vector3(point.x,elevation+2.95,point.y),Color("ffe1b3"),1.16,13.7)
	var terrace_door := Door.new()
	terrace_door.name = "LakeBalconyDoors"
	terrace_door.position = Vector3(0,Villa.level_y,Villa.hall.end.y)
	inside.add_child(terrace_door)
	for side: float in [-1,1]:
		terrace_door.add_leaf(GATE_LEAF,Vector3(side*1.39,0,0),0 if side < 0 else PI,Vector3(1.38,3.57,.23),-side)
	doors["balcony"] = terrace_door
	for sofa: Vector2 in Villa.SETTEES:
		var wing := signf(sofa.x)
		var where := Vector3(sofa.x,Villa.level_y,sofa.y)
		Landmark.place(inside,COUCH,where,-wing*.72)
		solid(inside,where+Vector3.UP*.41,Vector3(1.86,.82,.75)).rotation.y=-wing*.72
		_lamp(Vector3(wing*9,Villa.level_y+3.3,-.4), Color("ffe5bd"),1.45,10.2)
	var desk_point:=Vector3(Villa.WRITING_DESK.x,Villa.level_y,Villa.WRITING_DESK.y)
	Landmark.place(inside,DESK,desk_point,.34)
	solid(inside,desk_point+Vector3.UP*.44,Vector3(1.34,.88,.68)).rotation.y=.34
	_lamp(Vector3(1,Villa.level_y+3.3,3.0), Color("ffdcad"),1.22,8.8)
	_lamp(Vector3(4.9,2.96,1.8), Color("ffe4bb"),.88,5.0)
	room_door = _wing_door("bedroom",ROOM_DOOR,-PI*.5)
	_wing_door("study",Vector3(-7.75,0,-1),-PI*.5)
	_wing_door("dressing",Vector3(-11.72,0,.9),0)
	for side: float in [-1.,1.]:
		var at := Vector3(-11.7+side*2.52,2,.9)
		_timber(castle_point(at),Vector3(2.97,4,.20),Color("e9d5bc"))
		solid(inside,at,Vector3(2.97,4,.20))
	Landmark.place(inside,COUCH,Vector3(-4,0,1),.40)
	Landmark.place(inside,DESK,Vector3(-11.4,0,-4.7))
	# Leave a clear bedside aisle between the couch and the mattress.
	Landmark.place(inside,COUCH,Vector3(14.5,0,-4.2),-PI*.5)
	_timber(castle_point(Vector3(12,.21,-3.8)),Vector3(1.88,.42,2.14),Color("956449"))
	_timber(castle_point(Vector3(12,.53,-3.8)),Vector3(1.82,.22,2.04),Color("cad9ce"))
	_timber(castle_point(Vector3(12,.52,-4.89)),Vector3(1.90,1.04,.12),Color("956449"))
	for side: float in [-1,1]:
		_timber(castle_point(Vector3(12+side*.43,.70,-4.50)),Vector3(.74,.14,.44),Color("eee5cb"))
	solid(inside,Vector3(12,.32,-3.8),Vector3(1.88,.64,2.14))
	var mirror_local := castle_local(MIRROR_SITE)
	mirror = Landmark.place(inside,preload("res://games/princess/assets/lakeside_mirror.glb"),Vector3(mirror_local.x,0,mirror_local.y),PI*.5)
	for x: float in [-11,0,12]: _lamp(Vector3(x,3.6,-2),Color("ffe0ae"),1.25,9)
	_lamp(Vector3(-14.4,2.5,3.5),Color("ffedd9"),1.12,5.4)
	_exit_sign = _placard(inside,"庭院",Vector3(0,3.75,5.75),Color("ffe7b7"),15)

func _wing_door(key: String,at: Vector3,angle: float) -> Door:
	var door := Door.new()
	door.position = at
	inside.add_child(door)
	var hinge := Vector3(0,0,-1.04) if angle!=0 else Vector3(-1.04,0,0)
	door.add_leaf(ROOM_LEAF,hinge,angle,Vector3(2.08,2.82,.20),1.0)
	doors[key] = door
	return door

static func castle_local(point: Vector2) -> Vector2:
	return CASTLE_SITE-point

func castle_point(point: Vector3) -> Vector3:
	return Vector3(CASTLE_SITE.x-point.x,castle_height+point.y,CASTLE_SITE.y-point.z)

static func castle_ground_room(p: Vector2) -> String:
	if HALL_FLOOR.has_point(p): return "客厅"
	if ROOM_FLOOR.has_point(p): return "卧室"
	if WEST_FLOOR.has_point(p): return "衣帽间" if p.y>.9 else "书房"
	if Villa.rear_hall.has_point(p): return "藏书大厅"
	return Courtyard.room_at(p)

static func mainland_room(p: Vector2) -> String:
	if Rect2(ARMORY-Vector2(6.4,6),Vector2(12.8,12)).has_point(p): return "装备收藏馆"
	if Rect2(GARAGE-Vector2(6.4,6),Vector2(12.8,12)).has_point(p): return "跑车收藏馆"
	return ""

func room_at(p: Vector2) -> String:
	var inside_castle := castle_ground_room(castle_local(p))
	return inside_castle if not inside_castle.is_empty() else mainland_room(p)

func location_name(world_point: Vector3) -> String:
	var p := Vector2(world_point.x, world_point.z)
	var local := castle_local(p)
	var h := world_point.y - castle_height
	var upper := Villa.room_name(local,h)
	if not upper.is_empty(): return upper
	if h >= -.5 and h < Villa.level_y-.23:
		return castle_ground_room(local)
	var gallery := mainland_room(p)
	if not gallery.is_empty() and absf(world_point.y-ground(p).y) < Villa.level_y-.23: return gallery
	return ""

func on_upper_floor(world_point: Vector3) -> bool:
	return Villa.upstairs(castle_local(Vector2(world_point.x,world_point.z)),world_point.y-castle_height)

func furnishing_base(point: Vector2, upper: bool) -> Vector3:
	if upper or not castle_ground_room(castle_local(point)).is_empty():
		return Vector3(point.x,castle_height+(Villa.level_y if upper else 0.0),point.y)
	return ground(point)

func in_residence(world_point: Vector3) -> bool:
	return not location_name(world_point).is_empty()

func update_gate_signs(indoors: bool) -> void:
	_gate_sign.visible = not indoors
	_exit_sign.visible = indoors

func ground(at: Vector2) -> Vector3:
	return Vector3(at.x,Geo.floor_at(at),at.y)

func protection_at(point: Vector2, radius: float, upper := false) -> String:
	if Geo.YUNLAN_BOUNDS.grow(radius).has_point(point): return "漂游岛为步行游览区，请在岛外建造"
	var local := castle_local(point)
	if not upper:
		var court := Courtyard.placement_error(local,radius)
		if not court.is_empty(): return court
	var footprint := Villa.placement_error(local,radius,upper)
	if upper or not footprint.is_empty(): return footprint
	if is_finite(Geo.Atlas.deck_at(point,radius+.38)): return "请给桥面与上桥步道留出空间"
	if is_finite(Geo.Atlas.country_dock_at(point,radius)): return "请给乡野渡口留出通行空间"
	if is_finite(Geo.Atlas.winter_dock_at(point,radius)): return "请给冬湖栈桥留出通行空间"
	for station: Vector2 in Frontier.Gondola.map_stations():
		if point.distance_squared_to(station)<(radius+12.0)**2: return "请给索道站台留出通行空间"
	if Geo.Harbor.ISLAND_PIER.grow(radius).has_point(point) or Geo.Harbor.port_pier.grow(radius).has_point(point) or Geo.Harbor.paving_at(point)>.30:
		return "请给渡口和港城街道留出通行空间"
	for portal: Dictionary in Underground.Plan.Layout.data.portals:
		if point.distance_squared_to(Underground.Plan.surface_at(portal)) < (radius+5.0)*(radius+5.0):
			return "请给洞穴入口留出空间"
	if Geo.hunt_contains(point): return "猎场保留自然生态"
	for side: float in [-1.0,1.0]:
		if local.distance_to(Villa.tower_site(side)) < Villa.tower_radius+radius: return "请与城堡塔楼留出间距"
	for lamp in _fixed_lamps:
		if point.distance_squared_to(lamp) < (radius + .24) ** 2: return "请给路灯留出空间"
	if point.distance_to(STEWARD)<radius+1.2: return "请给管家的托运处留出通道"
	if not room_at(point).is_empty():
		if point.distance_to(AQUARIUM)<radius+1.1 or point.distance_to(STUDY_PHOTO)<radius+.75: return "请给展品留出参观空间"
		for entry: Door in doors.values():
			if entry.position.y > 2.0: continue
			if Vector2(entry.position.x,entry.position.z).distance_to(local)<radius+1.67: return "请给房门留出通道"
		if point.distance_to(STAND)<radius+1.3 or point.distance_to(GUN_STAND)<radius+1.3 or point.distance_to(BLADE_STAND)<radius+1.3 or point.distance_to(MIRROR_SITE)<radius+1.4: return "请给展位留出空间"
		for rect: Rect2 in [HALL_FLOOR,ROOM_FLOOR,WEST_FLOOR]:
			if rect.has_point(local) and not rect.grow(-radius-.35).has_point(local): return "请与墙面留出间距"
		for center: Vector2 in [GARAGE,ARMORY]:
			var rect := Rect2(center-Vector2(6.4,6),Vector2(12.8,12))
			if rect.has_point(point) and not rect.grow(-radius-.35).has_point(point): return "请与墙面留出间距"
		return ""
	if point.distance_to(GATE)<radius+4 or point.distance_to(STABLE_SITE)<radius+5 or point.distance_to(FOUNTAIN)<radius+3: return "请给出入口和设施留出空间"
	if Geo.RACE.grow(radius).has_point(point): return "请给赛车场赛道留出通行空间"
	if point.distance_to(RANGE_SITE)<radius+11: return "请让开训练场"
	for path in protected_paths:
		var line: Array = path.line
		for i in range(1, line.size()):
			var nearest := Geometry2D.get_closest_point_to_segment(point, line[i - 1], line[i])
			if point.distance_to(nearest) < float(path.clearance) + radius:
				return str(path.reason)
	return Geo.land_protection(point,radius)

static func race_curve() -> Array[Vector2]:
	var line: Array[Vector2] = []
	var count := RACE_POINTS.size()
	for i in count:
		var current: Vector2 = RACE_POINTS[i]
		var next: Vector2 = RACE_POINTS[(i + 1) % count]
		for j in 5:
			line.append(current.cubic_interpolate(next, RACE_POINTS[posmod(i - 1, count)], RACE_POINTS[(i + 2) % count], j / 5.0))
	line.append(line[0])
	return line

func _build_race_markings() -> void:
	var line := race_curve()
	for i in range(0, line.size() - 1, 2):
		var center := line[i]
		var forward := center.direction_to(line[i + 1])
		_path([center, center + forward * .68], .12, "", Color("f0deae"), .146)
		var side := forward.orthogonal()
		for sign_value: float in [-1.0, 1.0]:
			var border := center + side * 1.58 * sign_value
			_path([border, border + forward * .77], .23, "", Color("b19a76"), .143)
	var start: Vector2 = RACE_POINTS[0]
	var normal := start.direction_to(RACE_POINTS[1]).orthogonal()
	_path([start - normal * 1.80, start + normal * 1.80], .34, "", Color("f6eacc"), .153)

func solid(parent: Node3D, at: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = at
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	parent.add_child(body)
	return body

func _placard(parent: Node3D, caption: String, at: Vector3, tint: Color, end: float, keep_in_sights := false) -> Label3D:
	var text := Label3D.new()
	if not keep_in_sights: text.layers = 1 << (PLACE_LABEL_LAYER-1)
	text.font = preload("res://assets/ui_font.ttc")
	text.font_size = 34
	text.pixel_size = .008
	text.outline_size = 7
	text.modulate = tint
	text.text = caption
	text.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	text.position = at
	text.visibility_range_end = end
	parent.add_child(text)
	return text

func _build_light() -> void:
	environment_node = WorldEnvironment.new()
	add_child(environment_node)
	outdoor_environment = Environment.new()
	environment_node.environment = outdoor_environment
	exterior_light = DirectionalLight3D.new()
	exterior_light.name = "Sunlight"
	add_child(exterior_light)
	lighting = Lighting.new()
	lighting.name = "EstateLighting"
	add_child(lighting)
	lighting.paving = stream.ground_material
	lighting.setup(outdoor_environment, exterior_light, [lake_material, shallows_material, stream.atlas_water])
	lighting.apply(clock.hours(), ground(SPAWN_SITE))

func _lamp(at: Vector3, color: Color, power: float, radius: float) -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = color
	light.light_energy = power
	light.omni_range = radius
	inside.add_child(light)

func _path(line: Array, width: float, protection := "请给主路留出通行空间", tint := Color("b4a17d"), offset := .072) -> Array:
	var road_line: Array = _smooth_road_line(line,clampf(width*.95,2.4,7.0)) if width >= 1.0 else line.duplicate()
	var shoulder_width := clampf(width*.17,.45,.90) if width >= 1.0 else 0.0
	var mesh_width := width+shoulder_width*2.0+width*.12
	var road_layer := 0.0
	var overlap_segments: Array[Dictionary] = []
	if width >= 1.0:
		var mesh_reach := width*.5+shoulder_width+width*.06
		var tested_pairs := {}
		var overlapping_ids := {}
		for current_index in range(1,road_line.size()):
			var current_a: Vector2 = road_line[current_index-1]
			var current_b: Vector2 = road_line[current_index]
			var query := Rect2(Vector2(minf(current_a.x,current_b.x),minf(current_a.y,current_b.y)),
				Vector2(absf(current_a.x-current_b.x),absf(current_a.y-current_b.y))).grow(mesh_reach)
			var first_cell := Vector2i(floori(query.position.x/ROAD_CLEARANCE_CELL),floori(query.position.y/ROAD_CLEARANCE_CELL))
			var last_cell := Vector2i(floori(query.end.x/ROAD_CLEARANCE_CELL),floori(query.end.y/ROAD_CLEARANCE_CELL))
			for cell_y in range(first_cell.y,last_cell.y+1):
				for cell_x in range(first_cell.x,last_cell.x+1):
					var bucket: Array = road_segment_grid.get(Vector2i(cell_x,cell_y),[])
					for segment_id: int in bucket:
						var pair := Vector2i(current_index,segment_id)
						if tested_pairs.has(pair): continue
						tested_pairs[pair]=true
						var previous: Dictionary = road_segments[segment_id]
						var reach := mesh_reach+float(previous.mesh_reach)
						if not _road_segments_overlap(current_a,current_b,previous.a,previous.b,reach): continue
						road_layer=maxf(road_layer,float(previous.layer)+ROAD_LAYER_STEP)
						if overlapping_ids.has(segment_id): continue
						overlapping_ids[segment_id]=true
						var half_width := float(previous.width)*.5
						var cover_bounds := Rect2(
							Vector2(minf(previous.a.x,previous.b.x),minf(previous.a.y,previous.b.y)),
							Vector2(absf(previous.a.x-previous.b.x),absf(previous.a.y-previous.b.y))).grow(float(previous.mesh_reach))
						overlap_segments.append({"a":previous.a,"b":previous.b,"bounds":cover_bounds,
							"half_width":half_width,"shoulder_width":previous.shoulder_width})
	if not protection.is_empty():
		protected_paths.append({"line": road_line.duplicate(), "clearance": width * .5 + .35, "reason": protection})
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var material: Material = _get_road_paint() if width >= 1.0 else StandardMaterial3D.new()
	if material is StandardMaterial3D:
		var marking := material as StandardMaterial3D
		marking.vertex_color_use_as_albedo = true
		marking.vertex_color_is_srgb = true
		marking.roughness = .95
	var closed: bool = road_line[0].is_equal_approx(road_line[-1])
	var first_index := road_line.size() - 2 if closed else 0
	var last_index := 1 if closed else road_line.size() - 1
	var has_geometry := false
	for i in range(1,road_line.size()):
		var a: Vector2 = road_line[i-1]
		var b: Vector2 = road_line[i]
		var axis := b-a
		var axis_length_squared := maxf(axis.length_squared(),.000001)
		var before: Vector2 = road_line[maxi(0, i - 2)] if i > 1 else road_line[first_index]
		var after: Vector2 = road_line[mini(i + 1, road_line.size() - 1)] if i < road_line.size() - 1 else road_line[last_index]
		var first_side := before.direction_to(b).orthogonal()
		var last_side := a.direction_to(after).orthogonal()
		var steps := maxi(1,ceili(a.distance_to(b) / 1.25))
		var across := 16 if width >= 1.0 else 4
		var samples := {}
		for step in steps:
			var first := a.lerp(b,float(step)/steps)
			var last := a.lerp(b,float(step+1)/steps)
			for stripe in across:
				for corner: Vector2i in [Vector2i(0,0),Vector2i(0,1),Vector2i(1,0),Vector2i(0,1),Vector2i(1,1),Vector2i(1,0)]:
					var key := Vector2i(step+corner.x,stripe+corner.y)
					if not samples.has(key):
						var center := first.lerp(last, corner.x)
						var edge_ratio := float(key.y) / across
						var edge := (edge_ratio - .5) * mesh_width
						var side_ratio := clampf((center-a).dot(axis)/axis_length_squared,0.0,1.0)
						var side := first_side.lerp(last_side,side_ratio).normalized()
						var p := center + side * edge
						var shoulder := smoothstep(.72,1.0,absf(edge_ratio*2.0-1.0))
						var grain := _road_noise(p*1.7)
						var road_color := tint.lerp(tint.lightened(.10),shoulder*.34)
						road_color = road_color.lightened(maxf(0.0,grain)*.055).darkened(maxf(0.0,-grain)*.075)
						if width >= 1.0 and material is ShaderMaterial:
							var organic_half_width := width*.5*(1.0+_road_noise(center*.28)*.11)
							var verge := smoothstep(organic_half_width,organic_half_width+shoulder_width,absf(edge))
							road_color.a = .5+signf(edge)*verge*.5
							var merged_core := 0.0
							for coverage: Dictionary in overlap_segments:
								if not coverage.bounds.has_point(p): continue
								var distance := _road_point_segment_distance(p,coverage.a,coverage.b)
								var inner_edge := maxf(0.0,float(coverage.half_width)-.18)
								var outer_edge := float(coverage.half_width)+float(coverage.shoulder_width)
								merged_core=maxf(merged_core,1.0-smoothstep(inner_edge,outer_edge,distance))
							road_color.a=lerpf(road_color.a,.5,merged_core)
						samples[key] = [ground(p)+Vector3.UP*(offset+road_layer),road_color]
					var sample: Array = samples[key]
					mesh.set_color(sample[1])
					mesh.add_vertex(sample[0])
					has_geometry = true
	if width >= 1.0:
		road_surfaces.append({"line": road_line.duplicate(), "width": width,
			"offset": offset, "layer": road_layer, "tint": tint})
		_index_road_surface(road_line,width,shoulder_width,road_layer)
	if not has_geometry:
		return road_line
	mesh.generate_normals()
	var road := MeshInstance3D.new()
	road.mesh = mesh.commit()
	road.material_override = material
	road.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	outside.add_child(road)
	return road_line

func _smooth_road_line(line: Array, corner_radius: float) -> Array:
	if line.size() < 3 or line.size() > 256:
		return line.duplicate()
	var result: Array[Vector2] = []
	var closed: bool = line[0].is_equal_approx(line[-1])
	var point_count := line.size()-1 if closed else line.size()
	var corners: Array[Dictionary] = []
	for i in point_count:
		if not closed and (i==0 or i==point_count-1):
			var endpoint: Vector2 = line[i]
			corners.append({"entry":endpoint,"exit":endpoint,"control":endpoint,"rounded":false,"steps":0})
			continue
		var previous: Vector2 = line[posmod(i-1,point_count)]
		var current: Vector2 = line[i]
		var next: Vector2 = line[(i+1)%point_count]
		var incoming := current-previous
		var outgoing := next-current
		var incoming_length := incoming.length()
		var outgoing_length := outgoing.length()
		if incoming_length<.05 or outgoing_length<.05:
			corners.append({"entry":current,"exit":current,"control":current,"rounded":false,"steps":0})
			continue
		var incoming_direction := incoming/incoming_length
		var outgoing_direction := outgoing/outgoing_length
		var turn_dot := incoming_direction.dot(outgoing_direction)
		if turn_dot>.992 or turn_dot<-.90:
			corners.append({"entry":current,"exit":current,"control":current,"rounded":false,"steps":0})
			continue
		var cut := minf(corner_radius,minf(incoming_length,outgoing_length)*.34)
		if cut<.20:
			corners.append({"entry":current,"exit":current,"control":current,"rounded":false,"steps":0})
			continue
		corners.append({"entry":current-incoming_direction*cut,"exit":current+outgoing_direction*cut,
			"control":current,"rounded":true,"steps":clampi(ceili(cut*2.0),4,48)})
	if closed:
		for corner: Dictionary in corners:
			var entry: Vector2 = corner.entry
			var exit: Vector2 = corner.exit
			result.append(entry)
			if not corner.rounded: continue
			var control: Vector2 = corner.control
			var steps := int(corner.steps)
			for step in range(1,steps+1):
				var t := float(step)/steps
				var inverse := 1.0-t
				result.append(entry*(inverse*inverse)+control*(2.0*inverse*t)+exit*(t*t))
		result.append(result[0])
		return result
	result.append(line[0])
	for i in range(1,point_count-1):
		var corner: Dictionary = corners[i]
		var entry: Vector2 = corner.entry
		var exit: Vector2 = corner.exit
		result.append(entry)
		if not corner.rounded: continue
		var control: Vector2 = corner.control
		var steps := int(corner.steps)
		for step in range(1,steps+1):
			var t := float(step)/steps
			var inverse := 1.0-t
			result.append(entry*(inverse*inverse)+control*(2.0*inverse*t)+exit*(t*t))
	result.append(line[-1])
	return result

func _update_lane_join() -> void:
	if not _road_paint: return
	var mouth := Vector4.ZERO
	for village in Geo.world_plan.villages:
		var link: PackedVector2Array = village.paths[0]
		if Geo.HUNT.has_point(link[0]):
			mouth = Vector4(link[0].x,link[0].y,link[1].x,link[1].y)
			break
	_road_paint.set_shader_parameter("lane_join", mouth)


func _get_road_paint() -> ShaderMaterial:
	if _road_paint == null:
		_road_paint = ShaderMaterial.new()
		_road_paint.shader = preload("res://games/princess/assets/lakeside_path.gdshader")
		_road_paint.set_shader_parameter("soil_detail",preload("res://games/cultivation/assets/trail_earth.webp"))
		_road_paint.set_shader_parameter("meadow_detail",preload("res://games/cultivation/assets/meadow_turf.webp"))
		_road_paint.set_shader_parameter("verge_tint",Color("6f8052"))
		_update_lane_join()
	return _road_paint

func _road_point_segment_distance(point: Vector2, a: Vector2, b: Vector2) -> float:
	var axis := b-a
	if axis.length_squared() <= .000001:
		return point.distance_to(a)
	var nearest := a+axis*clampf((point-a).dot(axis)/axis.length_squared(),0.0,1.0)
	return point.distance_to(nearest)

func _road_segments_overlap(a: Vector2,b: Vector2,c: Vector2,d: Vector2,reach: float) -> bool:
	if Geometry2D.segment_intersects_segment(a,b,c,d) is Vector2: return true
	return _road_point_segment_distance(a,c,d)<reach or _road_point_segment_distance(b,c,d)<reach \
		or _road_point_segment_distance(c,a,b)<reach or _road_point_segment_distance(d,a,b)<reach

func _road_noise(point: Vector2) -> float:
	var grid := point/4.2
	var cell := Vector2i(floori(grid.x),floori(grid.y))
	var fraction := Vector2(smoothstep(0.0,1.0,grid.x-cell.x),smoothstep(0.0,1.0,grid.y-cell.y))
	var top := lerpf(_road_hash(cell),_road_hash(cell+Vector2i(1,0)),fraction.x)
	var bottom := lerpf(_road_hash(cell+Vector2i(0,1)),_road_hash(cell+Vector2i(1,1)),fraction.x)
	return lerpf(top,bottom,fraction.y)

func _road_hash(cell: Vector2i) -> float:
	var value := sin(float(cell.x)*127.1+float(cell.y)*311.7+39.7)*43758.5453
	return fposmod(value,1.0)*2.0-1.0

func _build_range() -> void:
	practice.build(self,RANGE_SITE)
	sparring_post = SparringPost.new()
	sparring_post.position = ground(SPARRING_SITE)
	outside.add_child(sparring_post)
	_placard(outside,"剑术练习",sparring_post.position+Vector3.UP*2.35,Color("ffe5ad"),20)
	for i in 3:
		var site := RANGE_SITE+Vector2((i-1)*2.6,-6.4-.8*(i%2))
		var stand := Node3D.new()
		stand.position = ground(site)
		outside.add_child(stand)
		var target := Target.new()
		target.position = Vector3(0,1.32,0)
		target.set_meta("target_id",i)
		stand.add_child(target)
		targets.append(target)

func _finish_stone(node: Node3D,preserve_pigment := false) -> void:
	if lighting != null: lighting.bind_windows(node)
	for part: MeshInstance3D in node.find_children("*","MeshInstance3D",true,false):
		for i in part.mesh.get_surface_count():
			var mat:=part.get_active_material(i) as StandardMaterial3D
			if not mat: continue
			var waterfront := mat.resource_name.begins_with("Canal limestone") or mat.resource_name.begins_with("Lime plaster ")
			if not (waterfront or mat.resource_name in ["Shell plaster","Warm travertine","Pale limestone trim","Blue castle ashlar"] or mat.resource_name.begins_with("Ivory limestone")): continue
			if not _stone_finishes.has(mat):
				var finish:=ShaderMaterial.new()
				finish.shader=preload("res://games/princess/assets/rosewatch_stone.gdshader")
				finish.set_shader_parameter("aggregate",preload("res://games/cultivation/assets/yunling_limestone.webp"))
				var tint := mat.albedo_color if waterfront or preserve_pigment else Color("f0e1c6")
				if mat.resource_name=="Shell plaster": tint = Color("ead3b2")
				if mat.resource_name=="Blue castle ashlar": tint = Color("a8b3bd")
				finish.set_shader_parameter("pigment",tint)
				finish.set_shader_parameter("plaster",mat.resource_name.begins_with("Lime plaster ") or mat.resource_name=="Shell plaster")
				_stone_finishes[mat]=finish
			part.set_surface_override_material(i,_stone_finishes[mat])

func drivable(p: Vector2) -> bool:
	if Geo.pedestrian_only(p): return false
	if Geo.hunt_contains(p):
		if absf(p.y-Geo.BRIDGE.y)<10 and absf(p.x-Geo.BRIDGE.x)<17.5: return absf(p.y-Geo.BRIDGE.y)<2.30
		return _on_drive_line(p,"hunt_road",8.0)
	return _on_drive_line(p,"cart",4.2) or _on_drive_line(p,"shortcut",3.2) or Geo.RACE.has_point(p) or p.distance_to(GARAGE)<13 or _on_drive_line(p,"race_approach",8) or _on_drive_line(p,"field",7) or _on_drive_line(p,"stable",7) or _on_drive_line(p,"hunt",7)

func _on_drive_line(point: Vector2, id: String, radius: float) -> bool:
	var line: Array = _drivable_lines.get(id,[])
	return not line.is_empty() and Geo.on_road(point,line,radius)
