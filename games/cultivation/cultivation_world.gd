extends "res://games/cultivation/fantasy_world.gd"

const Landmark := preload("res://scripts/landmark.gd")
const MAIN_HALL := preload("res://games/cultivation/assets/models/sect_main_hall.glb")
const GALLERY := preload("res://games/cultivation/assets/models/sect_gallery.glb")
const GARDEN_WALL := preload("res://games/cultivation/assets/models/sect_garden_wall.glb")
const SILK_RACK := preload("res://games/cultivation/assets/models/sect_silk_rack.glb")
const MOUNTAIN_GATE := preload("res://games/cultivation/assets/models/qinglan_gate.glb")
const PATH_DAISIES := preload("res://games/cultivation/assets/models/path_daisies.glb")
const MEADOW_ELM := preload("res://games/cultivation/assets/models/meadow_elm.glb")

const Regions := preload("res://games/cultivation/cultivation_regions.gd")
const Data := preload("res://games/cultivation/cultivation_data.gd")
const Avatar := preload("res://scripts/rigged_avatar.gd")
const Profile := preload("res://scripts/character_profile.gd")
const Progress := preload("res://games/cultivation/cultivation_progress.gd")
const CampView := preload("res://games/cultivation/cultivation_pine_camp_view.gd")
const WaypointView := preload("res://games/cultivation/cultivation_waypoint_view.gd")
const FerryView := preload("res://games/cultivation/cultivation_ferry_view.gd")
const RoadView := preload("res://games/cultivation/cultivation_road_view.gd")
const ROAD_LAMP := preload("res://games/cultivation/assets/models/yunling_stone_lamp.glb")
const WaterView := preload("res://games/cultivation/cultivation_water_view.gd")
const CityView := preload("res://games/cultivation/cultivation_city_view.gd")
const CityPracticeView := preload("res://games/cultivation/cultivation_city_practice_view.gd")
const WolfView := preload("res://games/cultivation/cultivation_wolf_trail_view.gd")
const Props := preload("res://games/cultivation/cultivation_prop_models.gd")
const NpcAppearance := preload("res://games/cultivation/cultivation_npc_appearance.gd")
const QuestGround := preload("res://games/cultivation/cultivation_site_ground.gd")
const GroundTrails := preload("res://games/cultivation/cultivation_ground_trails.gd")
const TRAIL_ATLAS := preload("res://games/cultivation/assets/ground_trails.png")
const FOOT_CONTACT := preload("res://assets/foot_contact.gdshader")
const EXPLORER_LIGHT_MASK := 1 << 5
const SKY_FILL_OFFSET := Vector3(-0.55, 2.95, 0.80)
const YunlingView := preload("res://games/cultivation/cultivation_yunling_view.gd")
const Journey := Data.Journey
const FONT := preload("res://assets/ui_font.ttc")
const PINE_MASTER_TINT := Color("f5c990")
const PINE_TRANSMISSION_TINT := Color("a6dcd9")
const PINE_SCOUT_POINT: Vector2 = Data.Realms.SITES[Data.PINE_CAMP].point
const PINE_SCOUT_APPEARANCE := {
	"name": "林雁回", "bangs": 0, "face_width": 46.0, "face_length": 66.0,
	"eye_size": 51.0, "brow": 61.0, "smile": 33.0, "hair_length": 61.0,
	"hair_color": "#4d6460", "eye_color": "#708470", "skin_color": "#e5ba9c", "outfit_color": "#4b6261",
}

var guide: Avatar
var _explorer: CharacterBody3D
var _sky_fill: OmniLight3D
var wolf_hunter: Avatar
var actors: Dictionary[String, MorphAvatar] = {}
var waypoint_actors: Dictionary[String, MorphAvatar] = {}
var pine_master: Avatar
var _pine_master_name: Label3D
var _pine_master_transmission: Node3D
var pine_recovered_stock: Node3D
var pine_scout: Avatar
var herbs: Array[Node3D] = []
var gate: Node3D
var portal_ring: MeshInstance3D
var ferry_view: Node3D
var road_view: Node3D
var city_gates: Dictionary[String, Node3D] = {}
var city_practice: Dictionary[String, Node3D] = {}
var spring_herb: Node3D
var forge_apprentice: Avatar
var pharmacist: Avatar
var sect_disciples: Array[Avatar] = []
var _ungrounded_actors: Array[MorphAvatar] = []
static var _landscape_ground: ArrayMesh
static var _landscape_collision: ConcavePolygonShape3D
static var _actor_contact_mesh: PlaneMesh
static var _actor_contact_material: ShaderMaterial
static var _trail_grass: ShaderMaterial
var _canopy_clearings := PackedVector4Array()
var _woodland_leaves: Array[Transform3D] = []
static var _grass_clearings := _make_grass_clearings()

const Houses := preload("res://games/cultivation/cultivation_houses.gd")
const FrontierView := preload("res://games/cultivation/cultivation_frontier_view.gd")
var frontier_view: FrontierView
var yunling_terrain: YunlingView.Stream
var _frontier_resident: Avatar
var _resident_site := ""
var _street_walls: Array[Rect2] = []

func stream_frontier(point: Vector2, landing := false) -> void:
	if yunling_terrain: yunling_terrain.follow(point,landing)
	if frontier_view != null:
		frontier_view.follow(point, landing)
		_frontier_residents(point)

func house_checkpoint(point: Vector2) -> Vector2:
	if Data.Frontier.exterior(point):
		return Houses.safe_checkpoint(point)
	for house: Node3D in get_tree().get_nodes_in_group("cultivation_houses"):
		if not is_ancestor_of(house):
			continue
		var local := house.to_local(Vector3(point.x,house.global_position.y,point.y))
		var size: Vector2 = house.get_meta("floor_size")
		if absf(local.x)<size.x*.5+.32 and absf(local.z)<size.y*.5+.32:
			var door := house.to_global(Vector3(0,0,size.y*.5+3.25))
			return Vector2(door.x,door.z)
	return point

func _frontier_residents(point: Vector2) -> void:
	var site := Data.Frontier.site(Data.Frontier.cell_at(point)) if Data.Frontier.exterior(point) else {}
	var near_hub := not site.is_empty() and int(site.kind) <= 1 and point.distance_squared_to(site.point) < 44*44
	var id: String = site.id if near_hub else ""
	if id == _resident_site:
		return
	if is_instance_valid(_frontier_resident):
		_frontier_resident.get_parent().queue_free()
		_frontier_resident = null
	_resident_site = id
	if near_hub:
		var role := "驿娘" if int(site.kind) == 0 else "行商"
		_frontier_resident = _spawn_actor(id, site.point + Vector2(1.65,-0.65), {"name": str(site.province) + role}, 0.25, Color("edd496"))

func _terrain() -> void:
	const Chart := preload("res://games/cultivation/cultivation_chart_survey.gd")
	Chart.texture()
	Houses.warm_models()
	frontier_view = FrontierView.new()
	add_child(frontier_view)
	if _landscape_ground == null:
		var grid := NativeMesh.island_data(80, 1.4, 0.0, true)
		_landscape_ground = NativeMesh.from_batch(grid)
		if _landscape_ground == null:
			_landscape_ground = _terrain_mesh(80)
		if grid.size() == 5:
			_landscape_collision = ConcavePolygonShape3D.new()
			_landscape_collision.set_faces(grid[4])
		else:
			_landscape_collision = _landscape_ground.create_trimesh_shape()
	var grass := preload("res://games/cultivation/assets/meadow_ground.tres").duplicate() as ShaderMaterial
	GroundTrails.apply(grass, TRAIL_ATLAS)
	var ground := add_mesh(_landscape_ground, grass, Vector3.ZERO)
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var body := StaticBody3D.new()
	body.name = "TerrainCollision"
	var shape := CollisionShape3D.new()
	shape.shape = _landscape_collision
	body.add_child(shape)
	ground.add_child(body)
	WaterView.build_water(self, ground_height)
	yunling_terrain = YunlingView.build(self)

func _terrain_sample_height(x: float, z: float) -> float:
	return Journey.carve_height(x, z, height_at(x, z))

func ground_height(x: float, z: float) -> float:
	var point := Vector2(x,z)
	if Data.Frontier.exterior(point):
		return Data.Frontier.height(point)
	var island := _terrain_sample_height(x, z)
	return maxf(island, Data.Yunling.floor_at(Vector2(x, z))) if z < -64.0 else island

func water_depth_at(point: Vector3) -> float:
	return Journey.water_depth_at_height(point, ground_height(point.x, point.z))

func atlas_levels(point: Vector2) -> Vector2:
	var ground := ground_height(point.x,point.y)
	return Vector2(ground,road_height_at(point.x,point.y))

var opening_bridge_open := false
const OpeningBook := preload("res://games/cultivation/cultivation_opening_book.gd")

func road_height_at(x: float, z: float, reference_y := INF) -> float:
	var ground := ground_height(x, z)
	if opening_bridge_open and absf(x-OpeningBook.BRIDGE_A.x)<8 and absf(z-OpeningBook.BRIDGE_A.y)<14:
		var p:=Vector2(x,z)
		var a:=OpeningBook.BRIDGE_A
		var b:=OpeningBook.BRIDGE_B
		var along:=(p-a).dot(a.direction_to(b))
		if along>=0 and along<=a.distance_to(b) and absf((p-a).cross(a.direction_to(b)))<=1.0:
			var top:=lerpf(ground_height(a.x,a.y)+.075,ground_height(b.x,b.y)+.57,along/a.distance_to(b))
			if reference_y>=top-1.15: ground=maxf(ground,top)
	if frontier_view != null and absf(x-Data.Frontier.Huawu.CROSSING.x)<=34:
		ground = maxf(ground,Data.Frontier.Huawu.deck_height(Vector2(x,z),ground,reference_y,frontier_view.bridge_open))
	var ridge:=Data.Frontier.Ridge
	if x>=ridge.BRIDGE_B.x and x<=ridge.BRIDGE_A.x and absf(z-ridge.LOOKOUT.y)<=1.22:
		var deck:=ridge.bridge_top(x,Data.Frontier.height(ridge.BRIDGE_A)+.09,Data.Frontier.height(ridge.BRIDGE_B)+.09)
		if reference_y>=deck-1.2: ground=maxf(ground,deck)
	var upper := Data.Yunling.bridge_floor(Vector2(x, z))
	if upper > ground and reference_y >= upper - 1.6:
		return upper
	var bridge := Journey.bridge_at(Vector2(x, z))
	if not bridge.is_empty():
		return maxf(ground, Journey.bridge_floor(bridge, z, ground_height))
	return ground

func _ruins(cover: LoadingScreen = null) -> void:
	if cover != null:
		await cover.stage(46, "正在布置山门和渡口")
	var site_scenery := preload("res://games/cultivation/cultivation_quest_scenery.gd")
	site_scenery.snowmelt_pool(self)
	QuestGround.dress_yards(self)
	_build_mountain_gate()
	_build_sect()
	_build_guide()
	_build_wolf_landmarks()
	_build_herb_slope()
	_build_trial_gate()
	await _build_regions(cover)
	if cover != null:
		await cover.stage(65, "正在连接驿道和各城传送阵")
	_build_pine_master()
	_build_pine_lookout()
	_build_waypoints()
	_build_roadside_lanterns()
	_build_wish_gate_markers()
	ferry_view = FerryView.build(self, ground_height)
	road_view = RoadView.build(self, road_height_at)
	_build_city_landmarks()

func _mountains() -> void:
	WaterView.build_horizon(self)

func _vegetation() -> void:
	super._vegetation()
	for index in 4:
		var angle := 0.70 + index * 1.45
		var site := Journey.LAKE_CENTER + Vector2.from_angle(angle) * Journey.LAKE_RADII * (1.39 + 0.13 * (index % 2))
		if clear_for_waterway(site) or not nearest_actor(site, 6.5).is_empty():
			continue
		_plant_tree(site, FieldModels.Model.WILLOW if index < 2 else FieldModels.Model.PINE,
			0.79 + 0.08 * index, angle, index)
	for index in 8:
		var angle := index * 0.77
		var site := Journey.LAKE_CENTER + Vector2.from_angle(angle) * Journey.LAKE_RADII * (1.33 + 0.12 * (index % 2))
		var point := _ground(site)
		if point.y <= Journey.WATER_Y + 0.25:
			continue
		var stones := FieldModels.place(self, FieldModels.Model.STONES, point, Vector3.ONE, angle, index)
		stones.transform = _ground_stone(site, 0.62 + 0.09 * index, angle)

	QuestGround.canopy_floor(self,_canopy_clearings)
	var leaf := SphereMesh.new()
	leaf.radial_segments = 6
	leaf.rings = 2
	FieldModels.batch_mesh(self,"UnderstoryLeafLitter",leaf,_woodland_leaves,30.0,material("998957"))

func _plant_tree(site: Vector2, model: FieldModels.Model, size: float, facing: float, variation: int) -> void:
	super._plant_tree(site, model, size, facing, variation)
	var radius := size * 1.47
	_canopy_clearings.append(Vector4(site.x,site.y,radius*radius,radius))
	for i in 17:
		var point := site+Vector2.from_angle(i*2.40+facing)*sqrt((i+.5)/17.)*radius*1.2
		if _on_footpath(point):
			continue
		var leaf_size := Vector3(.095,.012,.038)*(.74+.14*(i%4))
		var basis := Basis(Vector3.UP,i*1.37+facing).scaled_local(leaf_size)
		_woodland_leaves.append(Transform3D(basis,_ground(point)+Vector3.UP*.047))

func _grass_material() -> Material:
	if _trail_grass == null:
		_trail_grass = ShaderMaterial.new()
		_trail_grass.shader = FieldModels.GRASS_SHADER
		GroundTrails.apply(_trail_grass, TRAIL_ATLAS)
	return _trail_grass

func _on_footpath(point: Vector2) -> bool:
	return GroundTrails.is_bare(point, TRAIL_ATLAS)

func _grass_cells() -> Array[Vector2i]:
	var cells := super._grass_cells()
	for site: Dictionary in Data.Waypoints.SITES.values():
		var point: Vector2 = site.point
		var center := Vector2i(floori(point.x / 8.0), floori(point.y / 8.0))
		for offset in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
			var cell: Vector2i = center + offset
			if cell not in cells:
				cells.append(cell)
	var lake := Vector2i((Journey.LAKE_CENTER / 8.0).floor())
	for z in range(-2, 3):
		for x in range(-2, 3):
			var cell := lake + Vector2i(x, z)
			if cell not in cells:
				cells.append(cell)
	return cells

static func _make_grass_clearings() -> PackedVector4Array:
	var clearings := PackedVector4Array()
	var pool := QuestGround.BEACON_POOL
	var yard := QuestGround.FORGE_YARD
	for spot: Vector3 in [Vector3(pool.x,pool.y,2.38),Vector3(yard.x,yard.y,2.15),Vector3(yard.x+2.0,yard.y+1.15,1.22)]:
		clearings.append(Vector4(spot.x,spot.y,spot.z*spot.z,spot.z))
	var connections := {}
	for edge: Array in Data.Waypoints.routes():
		for id: String in edge:
			connections[id] = int(connections.get(id,0))+1
	for id: String in connections:
		if connections[id] >= 3 and not Data.site(id).is_empty():
			var junction: Vector2 = Data.site(id).point
			clearings.append(Vector4(junction.x,junction.y,7.84,2.8))
	for id: String in Data.Cities.SITES:
		var gate := Data.city_gate_point(id)
		clearings.append(Vector4(gate.x, gate.y, 2.35 * 2.35, 2.35))
		var practice := Data.Cities.practice_point(id)
		var radius := CityPracticeView.GRASS_CLEARANCE
		clearings.append(Vector4(practice.x, practice.y, radius * radius, radius))
	return clearings

func _filter_grass(col: int, row: int, buffer: PackedFloat32Array) -> PackedFloat32Array:
	if buffer.is_empty() or DisplayServer.get_name() == "headless":
		return buffer
	var plot := Rect2(Vector2(col, row) * 8.0, Vector2.ONE * 8.0)
	var center := plot.get_center()
	# Include the tile half-width, the banks, and the longest bridge approach.
	var near_river := absf(center.y - Journey.river_center(center.x)) < 12.0
	var clearings := PackedVector4Array()
	for canopy in _canopy_clearings:
		if plot.grow(canopy.w).has_point(Vector2(canopy.x,canopy.y)):
			clearings.append(canopy)
	for clearing in _grass_clearings:
		if plot.grow(clearing.w).has_point(Vector2(clearing.x, clearing.y)):
			clearings.append(clearing)
	var near_lake := plot.grow(Journey.LAKE_RADII.x * 1.4).has_point(Journey.LAKE_CENTER)
	var near_coast := Journey.coast_distance(center) > -12.0
	if clearings.is_empty() and not near_river and not near_lake and not near_coast:
		return buffer
	if native_geometry:
		var zones := int(near_river) | (int(near_lake) << 1) | (int(near_coast) << 2)
		var filtered := NativeMesh.grass_filter(buffer, zones, clearings)
		if filtered.size() == 1:
			return filtered[0]
	var remaining := PackedFloat32Array()
	for index in range(0, buffer.size(), 12):
		var point := Vector2(buffer[index + 3], buffer[index + 11])
		if near_lake and Journey.lake_distance(point) < 1.29:
			continue
		if near_coast and Journey.coast_distance(point) > -3.9:
			continue
		if near_river and (absf(point.y - Journey.river_center(point.x)) < Journey.river_half_width(point.x) + 0.5 \
				or not Journey.bridge_at(point).is_empty()):
			continue
		var on_platform := false
		for clearing in clearings:
			if point.distance_squared_to(Vector2(clearing.x, clearing.y)) < clearing.z:
				on_platform = true
				break
		if not on_platform:
			remaining.append_array(buffer.slice(index, index + 12))
	return remaining

func _process(delta: float) -> void:
	super._process(delta)
	if is_instance_valid(_explorer) and _explorer.get_viewport() == get_viewport():
		stream_frontier(Vector2(_explorer.position.x, _explorer.position.z))
		_sky_fill.global_position = _explorer.global_position + SKY_FILL_OFFSET
	if is_instance_valid(_frontier_resident):
		_animate_actor(_frontier_resident, delta)
	var current_camera := get_viewport().get_camera_3d()
	if current_camera == null:
		return
	var viewpoint := current_camera.global_position
	for disciple: Avatar in sect_disciples:
		if viewpoint.distance_squared_to(disciple.global_position) < 625.0:
			_animate_actor(disciple, delta)
	if is_instance_valid(forge_apprentice) and viewpoint.distance_squared_to(forge_apprentice.global_position) < 625.0:
		_animate_actor(forge_apprentice, delta)
	if is_instance_valid(pharmacist) and viewpoint.distance_squared_to(pharmacist.global_position) < 625.0:
		_animate_actor(pharmacist,delta)
	if is_instance_valid(guide) and viewpoint.distance_squared_to(guide.global_position) < 625.0:
		_animate_actor(guide, delta)
	if is_instance_valid(wolf_hunter) and viewpoint.distance_squared_to(wolf_hunter.global_position) < 625.0:
		_animate_actor(wolf_hunter, delta)
	if is_instance_valid(pine_master) and viewpoint.distance_squared_to(pine_master.global_position) < 625.0:
		_animate_actor(pine_master, delta)
	if is_instance_valid(pine_scout) and viewpoint.distance_squared_to(pine_scout.global_position) < 625.0:
		_animate_actor(pine_scout, delta)
	for actor in actors.values():
		if viewpoint.distance_squared_to(actor.global_position) < 625.0:
			_animate_actor(actor, delta)
	_update_waypoint_actors(Vector2(viewpoint.x, viewpoint.z), delta)

func bind_explorer(explorer: CharacterBody3D) -> void:
	_explorer = explorer
	get_viewport().set_meta(CultivationNearbyCaption.VIEWER, explorer)
	_sky_fill = OmniLight3D.new()
	_sky_fill.name = "ExplorerSkyFill"
	_sky_fill.light_cull_mask = EXPLORER_LIGHT_MASK
	_sky_fill.light_color = Color("bedcfa")
	_sky_fill.light_energy = 0.54
	_sky_fill.light_specular = 0.045
	_sky_fill.omni_range = 4.0
	_sky_fill.omni_attenuation = 1.35
	add_child(_sky_fill)
	_sky_fill.global_position = explorer.global_position + SKY_FILL_OFFSET

func refresh_captions(explorer: Node3D, focus: String, has_action: bool, combat: bool) -> void:
	var viewer := explorer.global_position + Vector3.UP * 1.4
	var active := explorer.get_viewport()
	var nearest: CultivationNearbyCaption
	var distance := 3.5 * 3.5
	for label: CultivationNearbyCaption in get_tree().get_nodes_in_group(CultivationNearbyCaption.GROUP):
		if label.get_viewport() != active:
			continue
		if label.practice_target:
			label.update_distance(viewer)
		elif label.combat_only:
			label.update_distance(viewer, combat)
		elif not label.actor_id.is_empty():
			label.update_distance(viewer, focus == label.actor_id)
		else:
			label.update_distance(viewer, false)
			var separation := label.global_position.distance_squared_to(viewer)
			if focus.is_empty() and has_action and separation < distance:
				distance = separation
				nearest = label
	if nearest:
		nearest.update_distance(viewer)

func prepare_waypoint(id: String) -> void:
	if not Data.Waypoints.SITES.has(id) or waypoint_actors.has(id):
		return
	var site: Dictionary = Data.Waypoints.SITES[id]
	waypoint_actors[id] = _spawn_actor(id, site.point, site.appearance, -0.11, site.tint)

func prepare_camera_area(viewpoint: Vector3) -> void:
	_update_waypoint_actors(Vector2(viewpoint.x, viewpoint.z), 0.0)

func _update_waypoint_actors(viewpoint: Vector2, delta: float) -> void:
	for id: String in Data.Waypoints.SITES:
		var point: Vector2 = Data.Waypoints.SITES[id].point
		var distance := viewpoint.distance_squared_to(point)
		if distance < 484.0:
			prepare_waypoint(id)
			_animate_actor(waypoint_actors[id], delta)
		elif distance > 1089.0 and waypoint_actors.has(id):
			var anchor := waypoint_actors[id].get_parent() as Node3D
			anchor.hide()
			anchor.queue_free()
			waypoint_actors.erase(id)

func nearest_actor(point: Vector2, radius := 2.5, include_waypoints := true) -> String:
	var closest := ""
	var max_distance := radius * radius
	var sites: Dictionary = Data.GROUND_ACTORS if include_waypoints else Regions.SITES
	for id: String in sites:
		var site_point: Vector2 = sites[id].point
		var distance := point.distance_squared_to(site_point)
		if distance <= max_distance:
			closest = id
			max_distance = distance
	if is_instance_valid(pine_scout):
		var distance := point.distance_squared_to(PINE_SCOUT_POINT)
		if distance <= max_distance:
			closest = "pine_scout"
			max_distance = distance
	if is_instance_valid(pine_master) and point.distance_squared_to(Regions.PINE_MASTER_POINT) <= max_distance:
		return "pine_master"
	return closest

func region_at(point: Vector2) -> String:
	var id := nearest_actor(point, 13.0)
	if id == "pine_master":
		return Regions.SITES.pine_town.title
	if id == "pine_scout":
		return Data.Realms.SITES[Data.PINE_CAMP].title
	return "" if id.is_empty() else Data.GROUND_ACTORS[id].title

func clear_for_landmark(location: Vector2) -> bool:
	if Data.Sect.GROUNDS.has_point(location) or Journey.lake_distance(location) < 1.12 or Journey.coast_distance(location) > -4.0:
		return true
	for walls: Rect2 in _street_walls:
		if walls.grow(2).has_point(location):
			return true
	if not Data.nearest_city(location, 3.8).is_empty() or not Data.Cities.practice_city_at(location, 3.0).is_empty():
		return true
	var basin := Journey.basin_half_width(location.x)
	if basin > 0.0 and absf(location.y - Journey.river_center(location.x)) < basin + 2.0:
		return true
	if not nearest_actor(location, 13.0, false).is_empty() or not nearest_actor(location, 6.5).is_empty():
		return true
	for herb: Vector2 in Data.HERBS:
		if location.distance_to(herb) < 2.0:
			return true
	return location.distance_to(Data.GATE) < 3.0 or location.distance_to(Data.GUIDE) < 2.0

func clear_for_waterway(location: Vector2) -> bool:
	if Journey.lake_distance(location) < 1.29 or Journey.coast_distance(location) > -4.0:
		return true
	var width := Journey.river_half_width(location.x)
	return width > 0.0 and (absf(location.y - Journey.river_center(location.x)) < width + 2.0 \
		or not Journey.bridge_at(location).is_empty())

func _build_city_landmarks() -> void:
	var sites := Data.atlas_sites()
	for id: String in Data.Cities.SITES:
		var city: Dictionary = Data.Cities.SITES[id].duplicate()
		city.title = sites[id].title
		var gate_view := CityView.build(self, city, _ground(Data.city_gate_point(id)))
		gate_view.name = "CityGate_" + id
		city_gates[id] = gate_view
		var entrance := Data.Cities.practice_point(id)
		var approach: Vector2 = sites[id].point - entrance
		var practice_view := CityPracticeView.build(self, _ground(entrance), approach, city.tint, ground_height, id != "home")
		practice_view.name = "CityPractice_" + id
		city_practice[id] = practice_view

func _build_waypoints() -> void:
	for site: Dictionary in Data.Waypoints.SITES.values():
		WaypointView.build(self, site, _ground(site.point))

func _build_roadside_lanterns() -> void:
	const LAMP_SPACING := 82.0
	const MIN_LAMP_GAP := 34.0
	const SIDE_OFFSET := 2.45
	var root := Node3D.new()
	root.name = "RoadsideLanterns"
	add_child(root)
	var placed: Array[Vector2] = []
	var index := 0
	var sites := Data.atlas_sites()
	for edge: Array in Data.Waypoints.routes():
		var start: Dictionary = Data.site(str(edge[0]))
		var finish: Dictionary = Data.site(str(edge[1]))
		if start.is_empty() or finish.is_empty():
			continue
		var route := Journey.road_path(start.point, finish.point, str(edge[0]))
		var next_distance := 24.0
		var walked := 0.0
		for point_index in range(1, route.size()):
			var a: Vector2 = route[point_index - 1]
			var b: Vector2 = route[point_index]
			var length := a.distance_to(b)
			if length < 0.001:
				continue
			while next_distance < walked + length:
				var center := a.lerp(b, (next_distance - walked) / length)
				next_distance += LAMP_SPACING
				if not Journey.bridge_at(center).is_empty():
					continue
				var near_landmark := false
				for site: Dictionary in sites.values():
					if center.distance_squared_to(site.point) < 18.0 * 18.0:
						near_landmark = true
						break
				if near_landmark:
					continue
				var crowded := false
				for other: Vector2 in placed:
					if center.distance_squared_to(other) < MIN_LAMP_GAP * MIN_LAMP_GAP:
						crowded = true
						break
				if crowded:
					continue
				var tangent := a.direction_to(b)
				var across := tangent.orthogonal()
				var pair: Array[Vector2] = [center + across * SIDE_OFFSET, center - across * SIDE_OFFSET]
				var elevations: Array[float] = []
				var pair_is_grounded := true
				for foot: Vector2 in pair:
					var height := ground_height(foot.x, foot.y)
					var cross_slope := absf(ground_height(foot.x + 0.65, foot.y) - ground_height(foot.x - 0.65, foot.y))
					var along_slope := absf(ground_height(foot.x, foot.y + 0.65) - ground_height(foot.x, foot.y - 0.65))
					if height < -1.76 or maxf(cross_slope, along_slope) > 0.72:
						pair_is_grounded = false
						break
					elevations.append(height)
				if not pair_is_grounded or elevations.size() != 2 or absf(elevations[0] - elevations[1]) > 1.10:
					continue
				for side in pair.size():
					var foot := pair[side]
					var lamp := Landmark.place(root, ROAD_LAMP, Vector3(foot.x, elevations[side], foot.y))
					lamp.name = "RoadLantern_%02d_%s" % [index, "L" if side == 0 else "R"]
					var glow := OmniLight3D.new()
					glow.name = "WarmRoadGlow"
					glow.position.y = Landmark.LANTERN_CENTER
					glow.light_color = Color("f4c982")
					glow.light_energy = 0.32
					glow.omni_range = 6.4
					glow.shadow_enabled = false
					lamp.add_child(glow)
				placed.append(center)
				index += 1
			walked += length

func place_street_house(parent: Node3D, style: String, variant: int, center: Vector2, preferred: Vector2) -> Node3D:
	var reserved: Array = []
	for site: Dictionary in Data.atlas_sites().values():
		var p: Vector2 = site.point
		if p.distance_squared_to(center)<34*34:
			reserved.append(Vector3(p.x,p.y,2.6))
	for id: String in Data.Cities.SITES:
		for p: Vector2 in [Data.city_gate_point(id),Data.Cities.practice_point(id)]:
			if p.distance_squared_to(center)<34*34:
				reserved.append(Vector3(p.x,p.y,3.2))
	var sample := func(p: Vector2) -> float: return ground_height(p.x,p.y)
	var plot := Houses.street_plot(style,variant,center,preferred,sample,reserved,_street_walls)
	if plot.is_empty():
		return null
	var p: Vector2 = plot.point
	var span := Houses.dimensions(style,variant)
	if absf(sin(plot.yaw))>.5: span = Vector2(span.y,span.x)
	_street_walls.append(Rect2(p-span*.5,span))
	return Houses.place(parent,style,variant,parent.to_local(Vector3(p.x,plot.level,p.y)),plot.yaw)

func _build_regions(cover: LoadingScreen = null) -> void:
	for count in Regions.SITES.size():
		var id: String = Regions.SITES.keys()[count]
		var site: Dictionary = Regions.SITES[id]
		if cover != null:
			await cover.stage(51.0 + 13.0 * float(count) / Regions.SITES.size(), "正在准备%s的人物与地标" % site.title)
		var point: Vector2 = site.point
		actors[id] = _spawn_actor(id, point, site.appearance, -0.23 + 0.14 * count, site.tint)
		var marker := _ground(point + Vector2(-2.7, -0.75))
		var post := material("5f6250")
		_block(marker + Vector3.UP * 0.7, Vector3(0.13, 1.4, 0.13), post)
		_block(marker + Vector3.UP * 1.43, Vector3(1.75, 0.51, 0.13), post)
		_label_at(self, site.title, marker + Vector3(0, 1.43, 0.077), site.tint, 0.0061, false)
		match id:
			"forest":
				_build_forest(point)
			"snow":
				_build_pass(point)
			"ferry":
				_build_ferry(point)
			"marsh":
				_build_outpost(point)
			"forge":
				_build_forge(point)
			"archive":
				_build_archive(point)
			"tea":
				_build_tea_pavilion(point)
			"steppe":
				_build_steppe(point)
			"pine_town":
				_build_pine_town(point)

func _build_pine_master() -> void:
	pine_master = _spawn_actor(CampView.CAPTIVE_ID, Regions.PINE_MASTER_POINT, CampView.CAPTIVE_APPEARANCE, 0.3, PINE_MASTER_TINT)
	pine_master.name = "GuSui"
	var anchor := pine_master.get_parent() as Node3D
	anchor.name = "PineMaster"
	_pine_master_name = anchor.get_node("Nameplate") as Label3D
	_pine_master_name.name = "PineMasterName"
	_pine_master_transmission = Node3D.new()
	_pine_master_transmission.name = "PineMasterTransmission"
	anchor.add_child(_pine_master_transmission)
	var light := material(PINE_TRANSMISSION_TINT.to_html(false), true)
	_ring(_pine_master_transmission, Vector3.UP * 0.055, 0.49, 0.51, light).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var seal := BoxMesh.new()
	seal.size = Vector3(0.145, 0.145, 0.035)
	var token := _mesh(_pine_master_transmission, seal, light, Vector3(0.53, 1.37, 0.04))
	token.rotation.z = PI * 0.25
	token.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_set_pine_master_projection(true)

func pine_master_is_projection() -> bool:
	return is_instance_valid(_pine_master_transmission) and _pine_master_transmission.visible

func _set_pine_master_projection(projected: bool) -> void:
	_pine_master_transmission.visible = projected
	_pine_master_name.text = str(pine_master.settings.name) + (" · 传讯" if projected else "")
	_pine_master_name.modulate = PINE_TRANSMISSION_TINT if projected else PINE_MASTER_TINT

func _build_pine_lookout() -> void:
	pine_scout = _spawn_actor("pine_scout", PINE_SCOUT_POINT, PINE_SCOUT_APPEARANCE, -0.35, Color("d1ead5"))
	var wood := material("574941")
	var plank := material("9b7957")
	var canvas := material("4b6261")
	var perch := _ground(PINE_SCOUT_POINT + Vector2(-0.4, -2.75))
	_block(perch + Vector3.UP * 0.14, Vector3(3.50, 0.22, 1.42), plank)
	for x in [-1.58, 1.58]:
		for z in [-0.60, 0.62]:
			_block(perch + Vector3(x, 1.09, z), Vector3(0.18, 2.17, 0.18), wood)
	_roof(perch + Vector3.UP * 2.68, 3.78, 0.87, canvas, plank)
	var sign := _ground(PINE_SCOUT_POINT + Vector2(2.23, -0.87))
	_block(sign + Vector3.UP * 0.91, Vector3(0.15, 1.83, 0.14), wood)
	_block(sign + Vector3.UP * 1.75, Vector3(1.58, 0.36, 0.15), wood)
	_label_at(self, "松岫劫营", sign + Vector3(0, 1.75, 0.081), Color("e8cb97"), 0.0059, false)
	_lantern(perch + Vector3(-1.58, 1.99, 0.73), plank)

func _build_pine_town(point: Vector2) -> void:
	var stone := material("65776d")
	var timber := material("5c4b41")
	var oak := material("a88458")
	var tile := material("3c5d55")
	var brass := material("d0a665")
	var paper := material("e1b76e")
	var ember := material("efaf71", true)
	var stall := _ground(point + Vector2(0.1, -2.85))
	_block(stall + Vector3(0, 0.10, -0.1), Vector3(4.8, 0.25, 2.45), stone)
	_block(stall + Vector3(0, 1.39, -1.23), Vector3(4.2, 2.30, 0.13), oak)
	for x in [-2.25, 2.25]:
		for z in [-1.16, 1.13]:
			_block(stall + Vector3(x, 1.48, z), Vector3(0.20, 2.75, 0.21), timber)
		_lantern(stall + Vector3(x, 2.43, 1.26), brass)
	_roof(stall + Vector3.UP * 3.18, 5.1, 1.53, tile, brass)
	_block(stall + Vector3(0, 2.37, 1.53), Vector3(1.79, 0.36, 0.17), timber)
	_label_at(self, "松岫药铺", stall + Vector3(0, 2.37, 1.62), Color("f6dba2"), 0.0057, false)
	for y in [0.78, 1.29, 1.79]:
		_block(stall + Vector3(0, y, -0.87), Vector3(3.94, 0.09, 0.56), timber)
		var bottles := ["pine_dew", "pill", "pine_balm", "ember_elixir", "salve"]
		for column in 5:
			var id: String = bottles[(column + roundi(y * 2.0)) % bottles.size()]
			Props.place(self, id, stall + Vector3(-1.52 + column * 0.76, y + 0.045, -0.76),
				0.45 + 0.05 * (column % 2), (column - 2) * 0.12)
	for side in [-1.0, 1.0]:
		_block(stall + Vector3(side * 1.50, 0.64, 1.18), Vector3(1.10, 0.92, 0.58), timber)
		_block(stall + Vector3(side * 1.50, 1.10, 1.18), Vector3(1.24, 0.14, 0.69), oak)
	var crates := _ground(point + Vector2(2.82, -1.32))
	pine_recovered_stock = _anchor(crates)
	FieldModels.place(pine_recovered_stock, FieldModels.Model.CRATE, Vector3(-0.14, 0.01, 0.28),
		Vector3(0.63, 0.43, 0.53), -0.12, 1)
	FieldModels.place(pine_recovered_stock, FieldModels.Model.CRATE, Vector3(0.37, -0.02, -0.36),
		Vector3(0.63, 0.39, 0.51), 0.24, 2)
	pine_recovered_stock.hide()

	for i in 8:
		var step := _ground(point + Vector2(1.4 + 0.78 * i, 0.82 - 0.16 * i))
		_block(step + Vector3.UP * 0.018, Vector3(0.60, 0.13, 0.86), stone).rotation.y = sin(i * 2.1) * 0.20
	var court := _ground(Regions.PINE_MASTER_POINT + Vector2(2.35, -2.85))
	var base := CylinderMesh.new()
	base.rings = 0
	base.height = 0.27
	base.top_radius = 1.5
	base.bottom_radius = 1.65
	base.radial_segments = 10
	_mesh(self, base, stone, court + Vector3.UP * 0.10)
	_ring(self, court + Vector3.UP * 0.26, 1.10, 1.14, brass)
	_ring(self, court + Vector3.UP * 0.27, 0.53, 0.58, ember)
	_block(court + Vector3(0, 0.92, -0.13), Vector3(0.10, 1.35, 0.11), timber)
	_block(court + Vector3(0, 1.38, -0.075), Vector3(0.41, 0.67, 0.05), paper)
	_block(court + Vector3(0, 1.37, -0.046), Vector3(0.065, 0.40, 0.011), ember).rotation.z = 0.46
	_block(court + Vector3(0, 0.35, 1.21), Vector3(1.10, 0.18, 0.20), timber)
	_label_at(self, "火印试法台", court + Vector3(0, 0.35, 1.32), Color("f5c990"), 0.0044, false)
	var pines := [Vector2(-4.3, -3.9), Vector2(5.1, -6.1), Vector2(10.6, -5.9)]
	for i in pines.size():
		var tree := FieldModels.place(self, FieldModels.Model.PINE, _ground(point + pines[i]),
			Vector3(0.57, 0.72 + i * 0.07, 0.57), i * 1.15, i)
		tree.name = "TownPine%d" % i

func _build_forest(point: Vector2) -> void:
	var timber := material("655744")
	place_street_house(self,"bamboo",0,point,point+Vector2(-.5,-6.2))
	for row in range(2):
		var bed := _ground(point + Vector2(3.8 + row * 1.25, -1.2))
		_block(bed + Vector3.UP * 0.14, Vector3(1.04, 0.31, 3.12), timber)
		for stalk in 5:
			var position := bed + Vector3(0, 0.295, (stalk - 2.0) * 0.53)
			Props.place(self, "sage", position, 0.84 + 0.06 * (stalk % 2), stalk * 1.12, stalk + row)

func _build_pass(point: Vector2) -> void:
	var rock := material("7792a2")
	var snow := material("e3f1f0")
	var bronze := material("5b6978")
	var route := _ground(point + Vector2(0, -5.25))
	var platform := _block(route + Vector3.UP * 0.06, Vector3(7.9, 0.23, 3.72), snow)
	platform.rotation.y = -0.08
	for side in [-1.0, 1.0]:
		var column := _ground(point + Vector2(side * 2.65, -4.55))
		_block(column + Vector3.UP * 1.35, Vector3(1.09, 2.7, 1.11), rock, true)
		_block(column + Vector3.UP * 2.68, Vector3(1.35, 0.26, 1.27), snow)
		_lantern(column + Vector3(0, 2.11, 0.71), bronze)
		for index in 4:
			var deposit := _ground(point + Vector2(side * (3.9 + index * 0.48), -0.3 - index * 1.25))
			var crystal_mesh := PrismMesh.new()
			crystal_mesh.size = Vector3(0.42 + index * 0.18, 0.9 + index * 0.28, 0.5 + index * 0.21)
			var cluster := _mesh(self, crystal_mesh, snow, deposit + Vector3.UP * 0.42)
			cluster.rotation.z = side * (0.23 + index * 0.07)
	_block(route + Vector3(0, 2.96, 0.68), Vector3(5.95, 0.48, 0.53), rock)
	_block(route + Vector3(0, 3.24, 0.68), Vector3(6.26, 0.18, 0.71), snow)

func _build_ferry(point: Vector2) -> void:
	var water := material("4c9ba7")
	var rim := material("73bbb6")
	var post := material("625b4b")
	var timber := material("9b8563")
	var dock := _ground(point + Vector2(0, -3.4))
	var pool := CylinderMesh.new()
	pool.rings = 0
	pool.height = 0.09
	pool.top_radius = 4.0
	pool.bottom_radius = 4.0
	pool.radial_segments = 48
	var basin := _mesh(self, pool, water, dock + Vector3.UP * 0.06)
	basin.scale = Vector3(1.48, 1.0, 0.72)
	for side in [-1.0, 1.0]:
		var ripples := _ring(self, dock + Vector3(side * 2.44, 0.12, -0.38), 1.21, 1.24, rim)
		ripples.scale.z = 0.58
		for section in 3:
			_block(dock + Vector3(side * 0.95, 0.32, section * 0.91 - 0.9), Vector3(0.16, 0.84, 0.16), post)
	for plank in 14:
		_block(dock + Vector3(0, 0.43, plank * 0.24 - 2.05), Vector3(2.0, 0.12, 0.23), timber)
	var boat := SphereMesh.new()
	boat.radial_segments = 20
	boat.rings = 10
	boat.radius = 1.0
	boat.height = 2.0
	var hull := _mesh(self, boat, post, dock + Vector3(2.34, 0.21, -0.25))
	hull.scale = Vector3(0.65, 0.17, 1.8)
	hull.rotation.y = -0.12
	_block(dock + Vector3(2.34, 0.38, -0.28), Vector3(1.15, 0.09, 0.3), timber)

func _build_outpost(point: Vector2) -> void:
	var posts := material("5f5745")
	var reeds := material("bcad69")
	var canvas := material("a96149")
	var trim := material("d9bd84")
	var stall := _ground(point + Vector2(0.7, -4.5))
	for x in [-2.1, 2.1]:
		for z in [-1.25, 1.25]:
			_block(stall + Vector3(x, 1.2, z), Vector3(0.17, 2.4, 0.17), posts)
	_roof(stall + Vector3.UP * 3.18, 4.9, 1.76, canvas, trim)
	_block(stall + Vector3(0, 0.82, 1.21), Vector3(3.75, 0.15, 0.84), posts)
	for crate in 4:
		FieldModels.place(self, FieldModels.Model.CRATE, stall + Vector3(-1.49 + crate * 0.92, 0.89, 1.19),
			Vector3(0.49, 0.26 + (crate % 2) * 0.12, 0.39), crate * 0.063 - 0.10, crate)
	for side in [-1.0, 1.0]:
		var lamp := _ground(point + Vector2(side * 3.54, -1.2))
		_block(lamp + Vector3.UP * 0.98, Vector3(0.16, 1.96, 0.16), posts)
		_lantern(lamp + Vector3.UP * 2.18, trim)
		for stalk in 8:
			var reed := _block(lamp + Vector3(side * (0.31 + stalk * 0.12), 0.44, cos(stalk) * 0.82), Vector3(0.035, 0.89, 0.035), reeds)
			reed.rotation.z = side * (0.11 + sin(stalk) * 0.17)

func _build_forge(point: Vector2) -> void:
	var brick := material("80483d")
	var charcoal := material("433d43")
	var brass := material("c98e59")
	var flame := material("ffb45d", true)
	var core := _ground(point + Vector2(0.2, -4.6))
	_block(core + Vector3.UP * 0.16, Vector3(5.4, 0.35, 3.1), charcoal, true)
	var mouth := core + Vector3(0, 0, 1.42)
	for x in [-1.25, 1.25]:
		_block(mouth + Vector3(x, 1.21, 0), Vector3(0.59, 1.78, 0.68), brick, true)
	_block(mouth + Vector3.UP * 2.2, Vector3(3.1, 0.31, 0.83), brass)
	_block(core + Vector3(0, 1.66, 0.98), Vector3(2.42, 2.63, 0.34), charcoal, true)
	_block(core + Vector3(0, 2.89, 0.64), Vector3(1.31, 2.35, 1.28), brick)
	_block(core + Vector3(0, 4.11, 0.64), Vector3(1.6, 0.23, 1.55), charcoal)
	for i in range(5):
		var heat := PrismMesh.new()
		heat.size = Vector3(0.24 + i % 2 * 0.08, 0.46 + (i * 2) % 3 * 0.12, 0.18)
		_mesh(self, heat, flame, mouth + Vector3((i - 2) * 0.32, 0.56, 0.27))
	var forge_light := OmniLight3D.new()
	forge_light.position = mouth + Vector3(0, 0.85, 0.8)
	forge_light.light_color = Color("ff9b57")
	forge_light.light_energy = 1.4
	forge_light.omni_range = 3.45
	add_child(forge_light)
	var anvil := _ground(point + Vector2(3.3, -1.75))
	_block(anvil + Vector3.UP * 0.42, Vector3(0.62, 0.84, 0.58), brick, true)
	_block(anvil + Vector3.UP * 0.93, Vector3(1.58, 0.25, 0.59), charcoal)
	var horn := PrismMesh.new()
	horn.size = Vector3(0.52, 0.25, 0.56)
	_mesh(self, horn, charcoal, anvil + Vector3(0.91, 0.93, 0)).rotation.z = -PI / 2.0
	var trough := _ground(point + Vector2(-3.75, -1.9))
	_block(trough + Vector3.UP * 0.37, Vector3(1.75, 0.74, 1.16), brick, true)
	_block(trough + Vector3.UP * 0.754, Vector3(1.44, 0.018, 0.86), material("527887"))

func _build_archive(point: Vector2) -> void:
	var stone := material("898b79")
	var stone_dark := material("626c64")
	var carving := material("b0b194")
	var paper := material("d8c698")
	for index in range(3):
		var x := float(index - 1) * 2.35
		var base := _ground(point + Vector2(x, -4.05 - (1.0 - absf(float(index - 1))) * 0.85))
		_block(base + Vector3.UP * 0.16, Vector3(1.62, 0.32, 0.91), stone_dark, true)
		_block(base + Vector3.UP * 1.35, Vector3(1.07, 2.34, 0.44), stone, true)
		_block(base + Vector3.UP * 2.48, Vector3(1.29, 0.22, 0.57), carving)
		_label_at(self, ["初刻", "风记", "旅印"][index], base + Vector3(0, 1.99, 0.239), Color("454b40"), 0.0053, false)
		for line in range(4):
			var stroke := _block(base + Vector3(0, 1.62 - line * 0.18, 0.233),
				Vector3(0.56 + (line + index) % 3 * 0.13, 0.044, 0.02), stone_dark)
			stroke.rotation.z = (float(line % 2) - 0.5) * 0.035
	var desk := _ground(point + Vector2(3.45, -1.62))
	for x in [-0.68, 0.68]:
		_block(desk + Vector3(x, 0.37, 0), Vector3(0.13, 0.74, 0.52), stone_dark)
	_block(desk + Vector3.UP * 0.78, Vector3(1.74, 0.12, 0.78), stone, true)
	_block(desk + Vector3(-0.18, 0.85, 0.04), Vector3(0.78, 0.024, 0.51), paper)
	var ink := CylinderMesh.new()
	ink.rings = 0
	ink.radial_segments = 24
	ink.top_radius = 0.16
	ink.bottom_radius = 0.18
	ink.height = 0.09
	_mesh(self, ink, stone_dark, desk + Vector3(0.44, 0.88, -0.06))
	_block(desk + Vector3(0.38, 0.86, 0.17), Vector3(0.45, 0.026, 0.033), carving).rotation.y = 0.21

func _build_tea_pavilion(point: Vector2) -> void:
	var frame := material("765a42")
	var boards := material("bda781")
	var tiles := material("53776c")
	var glaze := material("aabeb1")
	var pavilion := _ground(point + Vector2(-0.35, -5.5))
	_block(pavilion + Vector3.UP * 0.18, Vector3(5.8, 0.36, 3.9), boards, true)
	for x in [-2.28, 2.28]:
		for z in [-1.48, 1.48]:
			_block(pavilion + Vector3(x, 1.66, z), Vector3(0.21, 2.65, 0.21), frame, true)
		_lantern(pavilion + Vector3(x * 0.73, 2.54, 1.5), boards)
	_roof(pavilion + Vector3.UP * 3.66, 6.25, 2.23, tiles, glaze)
	_roof(pavilion + Vector3.UP * 4.02, 4.32, 1.55, tiles, glaze)
	for x in [-1.45, 1.42]:
		var table := pavilion + Vector3(x, 0.36, 0.30)
		_block(table + Vector3.UP * 0.40, Vector3(0.17, 0.81, 0.18), frame)
		_block(table + Vector3.UP * 0.83, Vector3(1.08, 0.10, 0.75), frame, true)
		for side in [-1.0, 1.0]:
			_block(table + Vector3(0, 0.31, side * 0.70), Vector3(0.49, 0.08, 0.37), frame)
			_block(table + Vector3(0, 0.16, side * 0.70), Vector3(0.24, 0.31, 0.26), boards)
		var kettle := SphereMesh.new()
		kettle.radial_segments = 20
		kettle.rings = 10
		kettle.radius = 0.18
		kettle.height = 0.29
		_mesh(self, kettle, glaze, table + Vector3(-0.14, 1.0, 0))
		_block(table + Vector3(0.03, 1.0, 0), Vector3(0.19, 0.044, 0.05), glaze).rotation.z = 0.31
		_block(table + Vector3(0.29, 0.928, 0.11), Vector3(0.115, 0.10, 0.106), glaze)
	for side in [-1.0, 1.0]:
		var chime := pavilion + Vector3(side * 2.0, 2.59, 1.66)
		for tube in range(3):
			_block(chime + Vector3((tube - 1) * 0.12, -tube * 0.034, 0), Vector3(0.023, 0.23, 0.024), glaze)

func _build_steppe(point: Vector2) -> void:
	var timber := material("705e51")
	var bronze := material("b58d53")
	var silk := material("625d8c")
	var stripe := material("c9aed0")
	for side in [-1.0, 1.0]:
		var banner := _ground(point + Vector2(side * 3.22, -2.64))
		_block(banner + Vector3.UP * 0.17, Vector3(0.82, 0.34, 0.74), timber, true)
		_block(banner + Vector3.UP * 1.98, Vector3(0.12, 3.94, 0.13), timber)
		_block(banner + Vector3.UP * 3.73, Vector3(1.42, 0.085, 0.085), bronze)
		_block(banner + Vector3(0, 3.16, 0.03), Vector3(1.17, 1.08, 0.042), silk)
		_block(banner + Vector3(0, 3.16, 0.061), Vector3(0.85, 0.09, 0.021), stripe)
		_block(banner + Vector3(0, 3.16, 0.061), Vector3(0.09, 0.81, 0.021), stripe)
		_block(banner + Vector3(side * 0.67, 3.70, 0), Vector3(0.17, 0.15, 0.14), bronze)
	for index in range(3):
		var target := _ground(point + Vector2((index - 1.0) * 1.85, -6.15 - absf(float(index - 1)) * 0.75))
		_block(target + Vector3.UP * 0.67, Vector3(0.17, 1.34, 0.25), timber)
		var board := CylinderMesh.new()
		board.rings = 0
		board.height = 0.12
		board.top_radius = 0.62
		board.bottom_radius = 0.62
		board.radial_segments = 20
		_mesh(self, board, timber, target + Vector3.UP * 1.44).rotation.x = PI / 2.0
		_ring(self, target + Vector3(0, 1.44, 0.076), 0.40, 0.46, bronze).rotation.x = PI / 2.0
		_ring(self, target + Vector3(0, 1.44, 0.082), 0.14, 0.20, stripe).rotation.x = PI / 2.0

func _sect_ground(offset: Vector2) -> Vector3:
	return _ground(Data.Sect.COURT + offset)

func _build_mountain_gate() -> void:
	var origin := _sect_ground(Vector2(0, -7))
	var cream := material("cac6ac")
	for i in 3:
		var step := origin + Vector3(0, 0.02 + i * 0.12, 1.15 - i * 0.42)
		_block(step, Vector3(6.5, 0.22, 1.35), cream)
	_block(origin + Vector3(0, 0.18, -0.12), Vector3(6.6, 0.42, 2.1), cream)
	Landmark.place(self, MOUNTAIN_GATE, origin)
	_label_at(self, "萝莉宗", origin + Vector3(0, 3.45, 0.46), Color("f8dfa1"), 0.007, false)
	_build_gate_verges()
	for x: float in [-2.3, 2.3]:
		_scenery_trunk(origin + Vector3(x, 1.98, 0), 0.26, 3.18)
	for point: Vector2 in [Vector2(-5.4, -5.8), Vector2(9.4, -14.2)]:
		var foot := _sect_ground(point)
		Landmark.place(self, MEADOW_ELM, foot, point.x * 0.13, 1.18)
		_scenery_trunk(foot + Vector3.UP * 1.45, 0.47, 2.85)
	for point: Vector2 in [Vector2(-4.6, -5.9), Vector2(-4.0, 1.7), Vector2(-3.1, 4.3),
			Vector2(-2.5, 7.0), Vector2(4.3, 1.1), Vector2(4.1, -2.2), Vector2(4.6, -5.2),
			Vector2(5.4, -8.5), Vector2(-4.8, -9.2), Vector2(-3.0, -11.4), Vector2(2.7, -13.1)]:
		var foot := _sect_ground(point)
		var blossoms := Landmark.place(self, PATH_DAISIES, foot)
		blossoms.basis = CityView.slope_basis(self, foot) * Basis(Vector3.UP, point.y)

func _build_gate_verges() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 49731
	var tufts: Array[Transform3D] = []
	var pebbles: Array[Transform3D] = []
	var path := GroundTrails.GATE_APPROACH
	for i in range(1, path.size()):
		var across := path[i - 1].direction_to(path[i]).orthogonal()
		for j in 10:
			var at := path[i - 1].lerp(path[i], (j + rng.randf()) / 10.0)
			var side := -1.0 if j % 2 else 1.0
			var point := at + across * side * rng.randf_range(0.94, 1.75)
			if absf(point.y + 7.0) < 1.85 or Data.Yunling.trail_clearance(Data.Sect.COURT + point) < 1.6:
				continue
			var size := rng.randf_range(0.35, 0.66)
			var basis := Basis(Vector3.UP, rng.randf() * TAU)
			tufts.append(Transform3D(basis.scaled(Vector3(size, size * 0.67, size)), _sect_ground(point)))
	# Small deposits just below the first step and outside the bend into the village.
	for bank: Vector2 in [Vector2(-1.85, -5.0), Vector2(1.62, -4.85), Vector2(-2.75, -11.65)]:
		for j in 3:
			var point := bank + Vector2(rng.randf_range(-0.39, 0.39), rng.randf_range(-0.29, 0.29))
			var size := rng.randf_range(0.13, 0.25)
			var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(size, size * 0.55, size))
			pebbles.append(Transform3D(basis, _sect_ground(point) - Vector3.UP * 0.007))
	var verge := Node3D.new()
	verge.name = "GateVerge"
	add_child(verge)
	FieldModels.batch(verge, FieldModels.Model.GRASS, tufts, 2, 26.0)
	FieldModels.batch(verge, FieldModels.Model.STONES, pebbles, 1, 28.0)

func _scenery_trunk(center: Vector3, radius: float, height: float) -> void:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	var body := StaticBody3D.new()
	body.position = center
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	add_child(body)

func _build_sect() -> void:
	var campus := Node3D.new()
	campus.name = "SectCourtyard"
	add_child(campus)
	# Seat the stone sill in the hillside at the end of the marked approach.
	var hall := Landmark.place(campus, MAIN_HALL, _sect_ground(Vector2(2,14.7))-Vector3.UP*.15, PI, 1.48)
	_build_hall_approach(hall)
	var gallery := Landmark.place(campus, GALLERY, _sect_ground(Vector2(12.5,8.8)), -PI*.5, 1.19)
	for landmark in [hall,gallery]:
		for part: MeshInstance3D in landmark.find_children("*","MeshInstance3D",true,false):
			part.create_trimesh_collision()
	_label_at(hall,"传法堂",Vector3(0,3.61,2.07),Color("ffe5ad"),.0065,false)
	_mesh(gallery,BoxMesh.new(),material("345b55"),Vector3(0,2.94,1)).scale = Vector3(1.72,.43,.12)
	_label_at(gallery,"听风廊",Vector3(0,2.94,1.08),Color("ffe5ad"),.0065,false)
	# The uphill doorway meets the court; the downhill wall sits on a stone terrace.
	var terrace := _sect_ground(Vector2(-8.45,6.4))
	var high := terrace.y
	var low := terrace.y
	for dx: float in [-2.55,0,2.55]:
		for dz: float in [-4.15,0,4.15]:
			var floor_y := ground_height(terrace.x+dx,terrace.z+dz)
			high = maxf(high,floor_y)
			low = minf(low,floor_y)
	terrace.y = high-.07
	_block(Vector3(terrace.x,(high+low)*.5-.2,terrace.z),Vector3(5.32,high-low+.3,8.53),material("97948d"),true)
	# The cloth hall faces east. Continue its two built-in steps down to the actual hillside.
	var stair_origin := terrace.x + Houses.dimensions("weaver",0).y*.5 + .62
	var run := .38
	var approach_y := ground_height(stair_origin+run*6.0,terrace.z)
	for i in 6:
		var x := stair_origin + run*(i+.5)
		var bed := ground_height(x,terrace.z)-.13
		var tread := lerpf(terrace.y,approach_y,float(i+1)/6.0)
		if tread > bed:
			_block(Vector3(x,(tread+bed)*.5,terrace.z),Vector3(run+.015,tread-bed,2.5),material("a49d8d"),true)
	var weaver := Houses.place(campus,"weaver",0,terrace,PI*.5)
	_label_at(weaver,"织衣阁",Vector3(0,3.53,2.72),Color("ffe5ad"),.0065,false)
	var wall_shape := BoxShape3D.new()
	wall_shape.size = Vector3(3.2, 1.85, 0.42)
	for x: float in [-15.3, 15.6]:
		for z: float in [4.4, 7.6, 10.8, 14.0]:
			_place_sect_wall(campus, Vector2(x, z), PI / 2.0, wall_shape)
	for x: float in [-12.8, -9.6, -6.4, 11.6, 14.8]:
		_place_sect_wall(campus, Vector2(x, 16.5), 0.0, wall_shape)
	Landmark.place(campus, SILK_RACK, _sect_ground(Vector2(-5.1, 8.5)), PI / 2.0)
	_mark_building_ground(campus)
	var welcome := _spawn_actor("sect_host", Data.Sect.RECEPTION, {"name":"接引弟子 · 桃枝",
		"hair_color":"#a76a75", "eye_color":"#805c68", "outfit_color":"#ce9a96"}, PI + 0.35, Color("ffe4bf"))
	var tailor := _spawn_actor("sect_tailor", Data.Sect.TAILOR, {"name":"织衣师 · 绮罗",
		"hair_color":"#54465e", "eye_color":"#655276", "outfit_color":"#a58dbe"}, 0.6, Color("ffe0ed"))
	sect_disciples.assign([welcome, tailor])
	pharmacist = _spawn_actor("sect_pharmacist", Data.Sect.PHARMACIST, {"name":"药师 · 青蘅",
		"hair_color":"#444a42","eye_color":"#678673","outfit_color":"#92aa85"},-1.96,Color("d4efb7"))
	var bank := Data.Sect.SPRING_HERB
	spring_herb = Landmark.place(self,preload("res://games/cultivation/assets/models/yunling_spring_herb.glb"),_ground(bank))
	spring_herb.name = "SpringHerb"
	spring_herb.visible = false

func _build_hall_approach(hall: Node3D) -> void:
	# A gently pitched stone apron meets the raised porch without a vertical lip.
	var toe := _ground(Vector2(hall.position.x,hall.position.z-6.8))-Vector3.UP*.055
	var sill := hall.position+Vector3(0,.215*hall.scale.y+.018,-4.10)
	var along := toe.direction_to(sill)
	var bed := Basis.looking_at(along,Vector3.UP)
	var ramp := _block((toe+sill)*.5-bed.y*.09,Vector3(2.85,.18,toe.distance_to(sill)),material("b4ae9c"),true)
	ramp.basis=bed
	for i in range(1,5):
		var seam:=_block(toe.lerp(sill,i/5.0),Vector3(2.84,.007,.021),material("969382"))
		seam.basis=bed
	_block(sill+Vector3(0,-.08,.35),Vector3(2.85,.16,.72),material("b4ae9c"),true)

func _place_sect_wall(campus: Node3D, point: Vector2, angle: float, shape: BoxShape3D) -> void:
	# The wall ends on either side of the marked trail to the chain bridge.
	var center := Data.Sect.COURT+point
	var half := Vector2.from_angle(-angle)*shape.size.x*.5
	for line: PackedVector2Array in Data.Yunling.trails:
		for i in range(1,line.size()):
			var nearest:=Geometry2D.get_closest_points_between_segments(center-half,center+half,line[i-1],line[i])
			if nearest[0].distance_squared_to(nearest[1]) < 1.25*1.25:
				return
	var panel := Landmark.place(campus, GARDEN_WALL, _sect_ground(point), angle)
	var body := StaticBody3D.new()
	panel.add_child(body)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = 0.78
	body.add_child(collider)

func _mark_building_ground(campus: Node3D) -> void:
	var plot := Data.Sect.BUILDING_GROUND
	var stone := material("868b77")
	var gold := material("d5ae68")
	for x: float in [plot.position.x - 0.5, plot.end.x + 0.5]:
		for z: float in [plot.position.y - 0.5, plot.end.y + 0.5]:
			var foot := _ground(Vector2(x, z))
			_block(foot + Vector3.UP * 0.23, Vector3(0.56, 0.46, 0.56), stone)
			_block(foot + Vector3.UP * 0.48, Vector3(0.46, 0.08, 0.46), gold)
	var sign_pos := _ground(Vector2(plot.end.x + 1.6, plot.get_center().y))
	var signpost := Landmark.place(campus, YunlingView.STELE, sign_pos, PI / 2.0)
	_label_at(signpost, "营建坪", Vector3(0, 1.02, 0.245), Color("fff0be"), 0.0032, false)

func _build_guide() -> void:
	guide = _spawn_actor("guide", Data.GUIDE, Data.GUIDE_APPEARANCE, -0.35, Color("fff0b8"))

func _build_wolf_landmarks() -> void:
	var hunter: Vector2 = Data.Commissions.HUNTER_POINT
	wolf_hunter = _spawn_actor("wolf_hunter", hunter, Data.Commissions.HUNTER_APPEARANCE, 0.24, Color("ffe0b3"))
	WolfView.build(self, _ground(hunter + Vector2(1.1, -0.7)), "hunter", "猎户的行装")
	var den: Vector2 = Data.Commissions.DEN_POINT
	var edge := Vector2(den.x - 0.48, den.y)
	WolfView.build(self, Vector3(edge.x, road_height_at(edge.x, edge.y), edge.y), "howl", "霁雪冰窟入口")

func _build_wish_gate_markers() -> void:
	var foundation := CylinderMesh.new()
	foundation.rings = 0
	foundation.height = 0.14
	foundation.top_radius = 0.58
	foundation.bottom_radius = 0.75
	foundation.radial_segments = 8
	var stone := material("495e61")
	var upright := BoxMesh.new()
	upright.size = Vector3(0.14, 1.30, 0.16)
	var seal := BoxMesh.new()
	seal.size = Vector3(0.38, 0.38, 0.085)
	for id: String in Data.Wishes.TOKEN_NAMES:
		if id in ["frost", Data.PINE_CAMP]:
			continue
		var info := Data.site(id)
		var point: Vector2 = info.point
		var gate := _anchor(Vector3(point.x, road_height_at(point.x, point.y), point.y))
		gate.name = "WishGate_" + id
		var tint: Color = Data.Realms.PALETTES[id][2]
		var light := material(tint.to_html(false), true)
		_add_wish_gate_piece(gate, foundation, Vector3.UP * 0.07, stone)
		for side: float in [-1.0, 1.0]:
			_add_wish_gate_piece(gate, upright, Vector3(side * 0.48, 0.70, 0), stone)
		var badge := _add_wish_gate_piece(gate, seal, Vector3.UP * 1.17, light)
		badge.rotation.z = PI * 0.25
		_label_at(gate, info.title + "入口", Vector3.UP * 1.82, tint, 0.0051)

func _add_wish_gate_piece(parent: Node3D, mesh: Mesh, point: Vector3, paint: Material) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.position = point
	piece.material_override = paint
	parent.add_child(piece)
	return piece

func _spawn_actor(id: String, point: Vector2, overrides: Dictionary, facing: float, tint: Color) -> Avatar:
	var anchor := _anchor(Vector3(point.x, road_height_at(point.x, point.y), point.y))
	var appearance := Profile.seeded_character(id, overrides)
	var actor := Avatar.spawn_in_world(anchor, appearance, facing)
	actor.enable_outdoor_fabric()
	NpcAppearance.dress(actor, id, Data.Waypoints.SITES.get(id, {}))
	var plate := _label_at(anchor, appearance.name, Vector3.UP * 2.18 * Profile.height_factor(appearance), tint, 0.0034) as CultivationNearbyCaption
	plate.name = "Nameplate"
	plate.actor_id = id
	plate.set_layer_mask_value(1,false)
	_ungrounded_actors.append(actor)
	set_physics_process(true)
	return actor

func _physics_process(_delta: float) -> void:
	for actor in _ungrounded_actors:
		if is_instance_valid(actor) and not actor.get_parent().is_queued_for_deletion():
			_plant_actor(actor)
	_ungrounded_actors.clear()
	set_physics_process(false)

func _plant_actor(actor: Avatar) -> void:
	var anchor := actor.get_parent() as Node3D
	var support := _actor_floor(anchor.global_position)
	if support.is_empty():
		return
	var normal: Vector3 = support.normal
	actor.set_meta("floor_normal", normal)
	_animate_actor(actor, 1.0)
	var sole_height := INF
	for part: Dictionary in actor.sources:
		for index in part.roles.size():
			if "Shoes" in String(part.roles[index]):
				for vertex: Vector3 in part.arrays[index][Mesh.ARRAY_VERTEX]:
					sole_height = minf(sole_height, vertex.y)
	var rig := actor.skeleton
	var correction := -INF
	for side in ["L", "R"]:
		var foot := rig.find_bone("J_Bip_%s_Foot" % side)
		var rest_y := rig.get_bone_global_rest(foot).origin.y
		var sole := Vector3(0, (sole_height if is_finite(sole_height) else 0.0) - rest_y, -0.045)
		var point := rig.to_global(rig.get_bone_global_pose(foot) * sole)
		var ground := _actor_floor(point)
		if not ground.is_empty():
			correction = maxf(correction, float(ground.position.y) - point.y)
	if is_finite(correction):
		anchor.global_position.y += correction - 0.008
		_add_actor_contact(anchor, support.position, normal)

static func _add_actor_contact(anchor: Node3D, point: Vector3, normal: Vector3) -> void:
	if _actor_contact_mesh == null:
		_actor_contact_mesh = PlaneMesh.new()
		_actor_contact_mesh.size = Vector2(0.62, 0.53)
		_actor_contact_material = ShaderMaterial.new()
		_actor_contact_material.shader = FOOT_CONTACT
		_actor_contact_material.set_shader_parameter("strength", 0.76)
	var contact := MeshInstance3D.new()
	contact.name = "FootContact"
	contact.mesh = _actor_contact_mesh
	contact.material_override = _actor_contact_material
	contact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	anchor.add_child(contact)
	contact.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, normal)), point + normal * 0.047)

func _actor_floor(point: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 0.62, point + Vector3.DOWN * 1.4, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit if not hit.is_empty() and Vector3(hit.normal).y >= 0.52 else {}

static func _animate_actor(actor: Avatar, delta: float) -> void:
	actor.animate(delta, 0.0, true, 0.0, 0.0, 0.0, actor.get_meta("floor_normal", Vector3.UP))

func _build_herb_slope() -> void:
	var stone := material("647d72")
	for index in Data.HERBS.size():
		var p := _ground(Data.HERBS[index])
		var pedestal := CylinderMesh.new()
		pedestal.rings = 0
		pedestal.height = 0.11
		pedestal.top_radius = 0.60
		pedestal.bottom_radius = 0.76
		pedestal.radial_segments = 9
		add_mesh(pedestal, stone, p + Vector3.UP * 0.06)
		var herb := _anchor(p)
		herbs.append(herb)
		Props.place(herb, "dew", Vector3.UP * 0.117, 1.12, index * 0.93, index)
		_label_at(herb, "青露草", Vector3.UP * 1.11, Color("c4ffe3"), 0.004)
	var marker := _ground(Vector2(10, -12))
	_block(marker + Vector3.UP * 0.66, Vector3(0.75, 1.45, 0.25), stone)
	_label_at(self, "药雾坡", marker + Vector3.UP * 1.66, Color("ddd8b4"), 0.005)

func _build_trial_gate() -> void:
	var p := _ground(Data.GATE)
	gate = _anchor(p)
	var base := CylinderMesh.new()
	base.rings = 0
	base.top_radius = 1.65
	base.bottom_radius = 1.83
	base.height = 0.24
	base.radial_segments = 12
	_mesh(gate, base, material("777e7c"), Vector3.UP * 0.09)
	var stone := material("5d726d")
	var jade := material("78e6d7", true)
	for x in [-1.15, 1.15]:
		_block(p + Vector3(x, 1.1, 0), Vector3(0.35, 2.2, 0.51), stone)
		_lantern(p + Vector3(x, 2.23, 0.12), jade)
	_block(p + Vector3.UP * 2.47, Vector3(2.82, 0.31, 0.48), stone)
	portal_ring = _ring(gate, Vector3.UP * 1.3, 0.87, 0.92, jade)
	portal_ring.rotation.x = PI / 2.0
	_label_at(gate, "照脉门", Vector3.UP * 2.95, Color("baf5e8"))

func sync_progress(_stage: int, gathered: Array[int]) -> void:
	for i in herbs.size():
		herbs[i].visible = i not in gathered
	portal_ring.visible = true

func sync_pine(progress: Progress) -> void:
	pine_recovered_stock.visible = (progress.pine_results & Data.PINE_CARGO) != 0
	var projected := (progress.pine_results & Data.PINE_RESCUED) == 0
	if pine_master_is_projection() != projected:
		_set_pine_master_projection(projected)

func _ground(pos: Vector2) -> Vector3:
	return Vector3(pos.x, ground_height(pos.x, pos.y), pos.y)

func _anchor(pos: Vector3) -> Node3D:
	var node := Node3D.new()
	node.position = pos
	add_child(node)
	return node

func _mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = mat
	instance.position = pos
	parent.add_child(instance)
	return instance

func _block(pos: Vector3, dimensions: Vector3, mat: Material, collision := false) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	return add_mesh(mesh, mat, pos, Vector3.ONE, collision)

func _roof(ridge: Vector3, width: float, run: float, tile: Material, edge: Material) -> void:
	for side in [-1.0, 1.0]:
		var slope := _block(ridge + Vector3(0, -0.27, run * 0.47 * side), Vector3(width, 0.20, run * 1.12), tile)
		slope.rotation.x = 0.31 * side
		_block(ridge + Vector3(0, -0.53, run * side), Vector3(width + 0.22, 0.10, 0.13), edge)
		for x in [-width / 2.0, width / 2.0]:
			var tip := _block(ridge + Vector3(x, -0.43, side * run), Vector3(0.46, 0.13, 0.18), edge)
			tip.rotation.z = signf(x) * 0.45
	_block(ridge + Vector3.UP * 0.06, Vector3(width + 0.14, 0.17, 0.24), edge)

func _lantern(pos: Vector3, trim: Material) -> void:
	Props.place(self, "lantern", pos - Vector3.UP * 0.18)
	_block(pos + Vector3(0, 0.28, -0.084), Vector3(0.12, 0.043, 0.23), trim)

func _ring(parent: Node3D, pos: Vector3, inner: float, outer: float, mat: Material) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	mesh.rings = 48
	mesh.ring_segments = 8
	return _mesh(parent, mesh, mat, pos)

func _label_at(parent: Node3D, caption: String, pos: Vector3, tint: Color, pixel := 0.0055, floating := true) -> Label3D:
	var text := CultivationNearbyCaption.new() if floating else Label3D.new()
	text.font = FONT
	text.font_size = 42
	text.pixel_size = pixel
	text.outline_size = 7 if floating else 0
	text.text = caption
	text.modulate = tint
	text.position = pos
	text.billboard = BaseMaterial3D.BILLBOARD_ENABLED if floating else BaseMaterial3D.BILLBOARD_DISABLED
	parent.add_child(text)
	return text
