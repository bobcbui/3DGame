extends Node3D

const Landmark := preload("res://scripts/landmark.gd")
const Map := preload("res://games/harbor/harbor_map.gd")
const Grove := preload("res://games/princess/island/island_grove.gd")
const FLOWER_RAIL := preload("res://games/harbor/assets/models/flower_balustrade.glb")
const SAILBOAT := preload("res://games/harbor/assets/models/lateen_boat.glb")
const GANTRY_CRANE := preload("res://games/shooter/assets/models/deck_lattice_crane.glb")
const FREIGHT_CASE := preload("res://games/shooter/assets/models/timber_freight_case.glb")

const WEST := Map.BOUNDS.position.x
const EAST := Map.BOUNDS.end.x
const NORTH := Map.BOUNDS.position.y
const SOUTH := Map.BOUNDS.end.y
const WATER_LEVEL := Map.WATER_LEVEL
const DRIVING_LIMIT := 1 << 4
const SPAWN := Vector3(-11.0, 0.06, 3.2)
const CAR_SPOTS := [
	Vector3(-3.6, 0.04, 4.8),
	Vector3(4.0, 0.04, -35.0),
	Vector3(-48.0, 0.04, -45.0),
	Vector3(95.0, 0.04, 111.0),
	Vector3(-35535.0, 0.0, -2525.0),
	Vector3(-24535.0, 0.0, -10025.0),
	Vector3(-9535.0, 0.0, -17625.0),
	Vector3(14465.0, 0.0, -5525.0),
	Vector3(-9535.0, 0.0, 13975.0),
]
const RIVAL_SPOTS := [Vector3(-20.0, 0.05, 1.0), Vector3(-25.0, 0.05, -4.8)]

const ASPHALT := Color("#414a50")
const CONCRETE := Color("#b2a493")
const CURB := Color("#e5d6c1")
const PAINT := Color("#efe6cc")
const OCHRE := Color("#e4b65f")
const DARK := Color("#293c43")
const WINDOW := Color("#36545f")
const WINDOW_LIT := Color("#82aaa8")
const GRASS := Color("#63846f")
const SAND := Color("#c5a581")
const TEAL := Color("#308c8a")
const LANTERN_GLASS := Color("#ecb36b")
const LANTERN_EMISSION := .62
const WINDOW_EMISSION := .65
const PATH_LIGHT_COUNT := 5
const PATH_LIGHT_REACH := 28.0
const GROVE_PATCHES := [
	{"center": Vector2(101, 128), "radius": Vector2(48, 43), "species": ["oak", "willow", "cherry"]},
	{"center": Vector2(153, -31), "radius": Vector2(37, 39), "species": ["oak", "willow", "pine"]},
	{"center": Vector2(-137, -24), "radius": Vector2(38, 31), "species": ["oak", "pine"]},
	{"center": Vector2(-63, -180), "radius": Vector2(92, 29), "species": ["oak", "pine"]},
	{"center": Vector2(119, -181), "radius": Vector2(83, 30), "species": ["oak", "pine"]},
]
const GROVE_SPACING := 9.2

var _materials: Dictionary[Color, StandardMaterial3D] = {}
var _boxes: Dictionary[Color, Array] = {}
var _environment: Environment
var _sun: DirectionalLight3D
var _rain: GPUParticles3D
var _water_sheen: ShaderMaterial
var _lantern_sockets := PackedVector3Array()
var _path_lights: Array[OmniLight3D] = []
var _path_lights_due := 0.0
var _airfield_lights: Array[OmniLight3D] = []
var _lighthouse_beam: SpotLight3D
var _lighthouse_glow: OmniLight3D
var _lighthouse_lens_material: StandardMaterial3D
var _hotel_door_pivots: Array[Node3D] = []
var _room_door_pivots: Dictionary[String, Array] = {}
var _room_lights: Dictionary[String, OmniLight3D] = {}
var _clock_minutes := 15.0 * 60.0 + 35.0
var _night_factor := 0.0
var _is_raining := false
var _lighthouse_phase := 0.0

var buildings: Array[Rect2] = []
var room_entries: Array[Dictionary] = []

signal terrain_progress(progress: float)
signal district_progress(progress: float)

func prepare_ground() -> void:
	name = "HarborWaterfront"
	_sky()
	var details := Map.detail_regions()
	var macro_cells := Vector2i(Map.BOUNDS.size / Map.MACRO_GRID)
	var total_tiles := ceili(float(macro_cells.x) / 32.0) * ceili(float(macro_cells.y) / 32.0)
	for detailed: Rect2 in details:
		var detail_cells := Vector2i(detailed.size / Map.GRID)
		total_tiles += ceili(float(detail_cells.x) / 96.0) * ceili(float(detail_cells.y) / 96.0)
	var built_tiles := 0
	for z in range(0, macro_cells.y, 32):
		for x in range(0, macro_cells.x, 32):
			var corner := Map.BOUNDS.position + Vector2(x, z) * Map.MACRO_GRID
			_terrain_tile(corner, Vector2i(mini(32, macro_cells.x - x), mini(32, macro_cells.y - z)), Map.MACRO_GRID, true)
			built_tiles += 1
			if built_tiles % 8 == 0:
				terrain_progress.emit(float(built_tiles) / total_tiles)
				await get_tree().process_frame
	for detailed: Rect2 in details:
		var detail_cells := Vector2i(detailed.size / Map.GRID)
		for z in range(0, detail_cells.y, 96):
			for x in range(0, detail_cells.x, 96):
				var corner := detailed.position + Vector2(x, z) * Map.GRID
				_terrain_tile(corner, Vector2i(mini(96, detail_cells.x - x), mini(96, detail_cells.y - z)), Map.GRID)
				built_tiles += 1
				if built_tiles % 8 == 0:
					terrain_progress.emit(float(built_tiles) / total_tiles)
					await get_tree().process_frame
	var ocean := PlaneMesh.new()
	ocean.size = Map.BOUNDS.size + Vector2(700, 850)
	var water := MeshInstance3D.new()
	water.name = "HarborWater"
	water.mesh = ocean
	var center := Map.BOUNDS.get_center()
	water.position = Vector3(center.x, WATER_LEVEL, center.y)
	var sheen := ShaderMaterial.new()
	sheen.shader = preload("res://games/harbor/harbor_water.gdshader")
	sheen.set_shader_parameter("depth_survey", Map.depth_texture())
	sheen.set_shader_parameter("survey_origin", Map.BOUNDS.position)
	sheen.set_shader_parameter("survey_extent", Map.BOUNDS.size)
	_water_sheen = sheen
	water.material_override = sheen
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)
	_barrier(Vector3(WEST - .5, 2400, center.y), Vector3(1, 5000, Map.BOUNDS.size.y + 2))
	_barrier(Vector3(EAST + .5, 2400, center.y), Vector3(1, 5000, Map.BOUNDS.size.y + 2))
	_barrier(Vector3(center.x, 2400, NORTH - .5), Vector3(Map.BOUNDS.size.x + 2, 5000, 1))
	_barrier(Vector3(center.x, 2400, SOUTH + .5), Vector3(Map.BOUNDS.size.x + 2, 5000, 1))
	_barrier(Vector3(-2, -.25, 24), Vector3(123, 2, .6), DRIVING_LIMIT)
	_build_bridge()
	_update_daylight()
	terrain_progress.emit(1.0)

func advance_environment(delta: float, focus: Vector3) -> void:
	_clock_minutes = fposmod(_clock_minutes + delta * 1.5, 1440.0)
	var rain_now := _clock_minutes >= 19.0 * 60.0 and _clock_minutes < 19.0 * 60.0 + 18.0
	if rain_now != _is_raining:
		_is_raining = rain_now
		_update_weather()
	if is_instance_valid(_rain):
		_rain.global_position = focus + Vector3.UP * 10.0
	_update_daylight()
	_path_lights_due -= delta
	if _path_lights_due <= 0.0:
		_path_lights_due = 0.16
		_update_path_lights(to_local(focus))
	for vehicle: Node in get_tree().get_nodes_in_group("harbor_headlight_vehicles"):
		vehicle.call("set_environment_night", _night_factor, focus.distance_to(vehicle.global_position))
	if is_instance_valid(_lighthouse_beam):
		_lighthouse_phase = fposmod(_lighthouse_phase + delta * 0.42, TAU)
		_lighthouse_beam.rotation.y = _lighthouse_phase

func time_label() -> String:
	var total := int(_clock_minutes)
	return "%02d:%02d" % [floori(float(total) / 60.0), posmod(total, 60)]

func weather_label() -> String:
	return "夜间阵雨" if _is_raining else ("夜色" if _night_factor > .68 else ("黄昏" if _night_factor > .25 else "晴朗"))

func _update_daylight() -> void:
	if not _environment or not _sun:
		return
	var solar_altitude := sin((_clock_minutes - 360.0) / 720.0 * PI)
	var sunlight := maxf(0.0, solar_altitude)
	var moonlight := smoothstep(-.03, .24, -solar_altitude)
	_night_factor = 1.0 - smoothstep(-.20, .36, solar_altitude)
	_environment.ambient_light_color = Color("91a5c1").lerp(Color("d3e8ed"), sunlight)
	_environment.ambient_light_energy = lerpf(.38, .62, sunlight)
	_environment.background_energy_multiplier = lerpf(.22, 1.0, sunlight)
	_environment.fog_light_color = Color("556c8c").lerp(Color("a3bbb7"), sunlight)
	_environment.fog_density = lerpf(.00013, .00022, sunlight) + (.00006 if _is_raining else 0.0)
	# Keep a single shadow-casting directional light through the day/night cycle.
	_sun.rotation_degrees = Vector3(-55.0 * sunlight - 32.0 * moonlight, _clock_minutes * .25 - 90.0, 0.0)
	_sun.light_color = Color("abc4ea").lerp(Color("ffdfad"), smoothstep(-.12, .30, solar_altitude))
	_sun.light_energy = lerpf(.045, .88, sunlight) + .15 * moonlight
	_sun.shadow_opacity = lerpf(1.0, .48, moonlight)
	for lamp in _airfield_lights:
		lamp.light_energy = _night_factor * .90
		lamp.visible = _night_factor > .01
	var lit_windows: StandardMaterial3D = _materials.get(WINDOW_LIT)
	if lit_windows:
		lit_windows.emission_energy_multiplier = _night_factor * WINDOW_EMISSION
	var lantern_glass: StandardMaterial3D = _materials.get(LANTERN_GLASS)
	if lantern_glass:
		lantern_glass.emission_energy_multiplier = _night_factor * LANTERN_EMISSION
	if is_instance_valid(_lighthouse_beam):
		_lighthouse_beam.light_energy = _night_factor * 3.2
	if is_instance_valid(_lighthouse_glow):
		_lighthouse_glow.light_energy = _night_factor * .65
	if is_instance_valid(_lighthouse_lens_material):
		_lighthouse_lens_material.emission_energy_multiplier = _night_factor * 2.2
	if _water_sheen:
		_water_sheen.set_shader_parameter("rain_intensity", 1.0 if _is_raining else 0.0)
		_water_sheen.set_shader_parameter("night_amount", moonlight)

func _update_path_lights(focus: Vector3) -> void:
	var nearby: Array[Vector3] = []
	if _night_factor > .01:
		for socket in _lantern_sockets:
			if focus.distance_squared_to(socket) < PATH_LIGHT_REACH * PATH_LIGHT_REACH:
				nearby.append(socket)
		nearby.sort_custom(func(a: Vector3, b: Vector3) -> bool:
			return focus.distance_squared_to(a) < focus.distance_squared_to(b))
	var cutoff := PATH_LIGHT_REACH
	if nearby.size() > _path_lights.size():
		cutoff = clampf(focus.distance_to(nearby[_path_lights.size()]), 13.0, PATH_LIGHT_REACH)
	for i in _path_lights.size():
		var light := _path_lights[i]
		light.visible = i < nearby.size()
		if light.visible:
			light.position = nearby[i]
			var fade := 1.0 - smoothstep(cutoff - 5.0, cutoff, focus.distance_to(light.position))
			light.light_energy = _night_factor * fade * 1.15

func _night_fixture(point: Vector3, size: Vector3) -> void:
	_box(point, size, LANTERN_GLASS)
	_lantern_sockets.append(point - Vector3.UP * size.y * .75)

func _update_weather() -> void:
	if is_instance_valid(_rain):
		_rain.emitting = _is_raining

func _terrain_tile(origin: Vector2, cells: Vector2i, step: float, skip_detail := false) -> void:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var triangles := PackedInt32Array()
	for z in cells.y + 1:
		for x in cells.x + 1:
			var point := origin + Vector2(x, z) * step
			var h := Map.sample(point)
			vertices.append(Vector3(point.x, h, point.y))
			normals.append(Vector3(Map.sample(point - Vector2.RIGHT * step) - Map.sample(point + Vector2.RIGHT * step), step * 2.0,
				Map.sample(point - Vector2.DOWN * step) - Map.sample(point + Vector2.DOWN * step)).normalized())
			colors.append(_land_tint(point, h))
	var stride := cells.x + 1
	for z in cells.y:
		for x in cells.x:
			if skip_detail and Map.is_detail(origin + Vector2(x + .5, z + .5) * step):
				continue
			var i := z * stride + x
			triangles.append_array(PackedInt32Array([i, i + 1, i + stride, i + 1, i + stride + 1, i + stride]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = triangles
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var tile := MeshInstance3D.new()
	tile.name = "TerrainTile"
	tile.mesh = mesh
	tile.material_override = _vertex_surface()
	add_child(tile)
	tile.create_trimesh_collision()

func _land_tint(point: Vector2, height: float) -> Color:
	if not Map.is_detail(point):
		var broad := sin(point.x * .00039 + point.y * .00016) * cos(point.y * .00028) * .045
		if height < -.33:
			return Color("4f7777").lerp(Color("274d5c"), clampf((Map.WATER_LEVEL - height) / 40.0, 0.0, .78))
		var highland := smoothstep(650.0, 1500.0, height)
		return GRASS.lerp(Color("829180"), highland * .72).lerp(Color("9aa981"), .24 + broad * 2.0)
	var shade := sin(point.x * .25 + point.y * .17) * cos(point.y * .41) * .05
	if height < -.33:
		return SAND.lerp(Color("8baca1"), smoothstep(-.33, -5.2, height)).darkened(maxf(0, shade))
	if absf(point.x) < 77.0 and point.y < 18.9 and point.y > -70.0:
		return CONCRETE.lerp(Color("d1c3b5"), .13 + shade)
	if point.y < -149.0:
		var rock := GRASS.lerp(Color("74817c"), smoothstep(6.0, 39.0, height) * .78)
		rock = rock.lerp(Color("b9c1b7"), smoothstep(48.0, 75.0, height) * .58)
		var trail := 1.0 - smoothstep(1.5, 3.3, Map.trail_distance(point))
		return rock.lerp(Color("b19471"), trail * .84).darkened(maxf(0.0, shade))
	var meadow := Color("60765c") if point.x > 98 and point.y < 24 else GRASS
	return meadow.lerp(Color("9aa981"), .29 + shade * 2.5)

func _vertex_surface() -> StandardMaterial3D:
	if not _materials.has(Color.TRANSPARENT):
		var surface := StandardMaterial3D.new()
		surface.vertex_color_use_as_albedo = true
		surface.vertex_color_is_srgb = true
		surface.roughness = .91
		_materials[Color.TRANSPARENT] = surface
	return _materials[Color.TRANSPARENT]

static func ground_height(z: float, x := 0.0) -> float:
	return Map.ground(Vector2(x, z))

func build_districts() -> void:
	district_progress.emit(0.0)
	await get_tree().process_frame
	_streets()
	_plaza()
	_streetcar_stop()
	district_progress.emit(0.06)
	await get_tree().process_frame
	_building(Vector2(-19, -38), Vector3(16, 16, 19), Color("#b38368"), 5)
	_building(Vector2(-37, -47), Vector3(15, 11, 12), Color("#e5ba88"), 3)
	_building(Vector2(-67, -9), Vector3(17, 13, 18), Color("#ad8f89"), 4)
	_building(Vector2(-61, -46), Vector3(13, 20, 17), Color("#b49a80"), 6)
	_building(Vector2(18, -38), Vector3(16, 19, 20), Color("#97a7a0"), 6)
	_building(Vector2(36, -44), Vector3(12, 25, 13), Color("#a9968d"), 8)
	_building(Vector2(63, -43), Vector3(15, 16, 18), Color("#8b9e9a"), 5)
	_building(Vector2(56.4, -9), Vector3(8.2, 10, 11), Color("#d3ae7f"), 3)
	_building(Vector2(25, -3), Vector3(20, 8, 12), Color("#d2b09b"), 2, "夜航咖啡")
	_building(Vector2(-42, -3), Vector3(12, 8, 13), Color("#e1bb93"), 2, "港湾车库")
	_sign("夜航咖啡", Vector3(24, 3.3, 3.09), 43, Color("#f5d6a1"))
	_sign("港湾车库", Vector3(-42, 3.3, 3.59), 44, Color("#d5efe0"))
	_sign("潮汐港", Vector3(14.4, 3.3, 19.05), 49, Color("#fbdf9d"))
	_sign("潮汐港", Vector3(14.4, 3.3, 18.85), 49, Color("#fbdf9d"), PI)
	_box(Vector3(14.4, 3.3, 18.95), Vector3(4.65, 0.87, 0.16), TEAL)
	for x in [12.3, 16.5]:
		_box(Vector3(x, 1.67, 18.95), Vector3(0.11, 3.32, 0.11), DARK, 0.0, true)
	for x in [-59.0, -44.0, -29.0, -14.0, 13.0, 28.0, 43.0, 58.0]:
		_palm(Vector3(x + 3.5, 0, 18.1))
	_bench(Vector3(-16, 0, 5.5))
	_bench(Vector3(-27, 0, 5.5))
	_bench(Vector3(12, 0, 17.8))
	_bench(Vector3(21, 0, 17.8))
	district_progress.emit(0.14)
	await get_tree().process_frame
	for center: Vector2 in Map.MAIN_PIERS:
		_pier(center)
	_waterfront_details()
	district_progress.emit(0.20)
	await get_tree().process_frame
	_outer_districts()
	district_progress.emit(0.24)
	await get_tree().process_frame
	_port_azure()
	_airfield()
	_build_northern_range()
	district_progress.emit(0.30)
	await get_tree().process_frame
	_build_macro_settlements()
	district_progress.emit(0.34)
	await get_tree().process_frame
	_build_macro_roads()
	district_progress.emit(0.38)
	await get_tree().process_frame
	await _build_groves()
	_flush_boxes()
	district_progress.emit(1.0)

func _build_macro_settlements() -> void:
	var houses := [
		[Vector2(-41, 23), Vector3(12, 7.5, 10), Color("c5a789"), 2],
		[Vector2(-19, 31), Vector3(10, 8.5, 9), Color("a8a995"), 2],
		[Vector2(18, 29), Vector3(13, 9, 11), Color("c8b28f"), 2],
		[Vector2(43, 17), Vector3(11, 7, 9), Color("ad9b86"), 2],
		[Vector2(26, -23), Vector3(15, 10, 13), Color("9eafa6"), 3],
		[Vector2(-24, -31), Vector3(14, 8.2, 11), Color("b9987c"), 2],
	]
	for id: String in Map.MACRO_REGIONS:
		var town: Dictionary = Map.MACRO_REGIONS[id]
		var center: Vector2 = town.point
		var ground := Map.ground(center)
		_sign(String(town.title), Vector3(center.x, ground + 4.2, center.y - 15.0), 36, Color("f0d8a3"))
		for i in houses.size():
			var detail: Array = houses[i]
			var point: Vector2 = center + detail[0]
			var tint: Color = detail[2]
			var names := ["临海客舍", "渔获铺", "林地小屋", "旧邮局", "山麓旅社", "岛民住家"]
			_building(point, detail[1], tint, int(detail[3]), "%s·%s" % [town.title, names[i]])
		_box(Vector3(center.x, ground + .08, center.y), Vector3(36, .08, 25), Color("a99779"))

func _build_macro_roads() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for route: Array in Map.MACRO_ROUTES:
		for segment in route.size() - 1:
			var start: Vector2 = route[segment]
			var finish: Vector2 = route[segment + 1]
			var steps := maxi(1, ceili(start.distance_to(finish) / 45.0))
			for step in steps:
				var a := start.lerp(finish, float(step) / steps)
				var b := start.lerp(finish, float(step + 1) / steps)
				var side := (b - a).normalized().orthogonal() * 5.2
				for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1),
					Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
					var base := a if corner.x == 0 else b
					var point := base + side * (-1.0 if corner.y == 0 else 1.0)
					surface.set_color(Color("998b73"))
					surface.add_vertex(Vector3(point.x, Map.ground(point) + .09, point.y))
	surface.generate_normals()
	var roads := MeshInstance3D.new()
	roads.name = "IslandScenicRoads"
	roads.mesh = surface.commit()
	roads.material_override = _vertex_surface()
	roads.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(roads)

func _build_groves() -> void:
	# Reuse My Space's authored SDF silhouettes, layered leaves and NPR bark;
	# scatter the trees against the harbor's own ground and road graph.
	var rng := RandomNumberGenerator.new()
	rng.seed = 0x71de4a21
	var stands: Dictionary[String, Array] = {"oak": [], "willow": [], "cherry": [], "pine": [], "cedar": []}
	var macro_stands: Dictionary[String, Array] = {"oak": [], "willow": [], "cherry": [], "pine": [], "cedar": []}
	var trunks: Array[Dictionary] = []
	var patches: Array[Dictionary] = []
	patches.append_array(GROVE_PATCHES)
	patches.append_array(Map.MACRO_GROVES)
	for patch_index in patches.size():
		var patch: Dictionary = patches[patch_index]
		var center: Vector2 = patch.center
		var radius: Vector2 = patch.radius
		var spacing := float(patch.get("spacing", GROVE_SPACING))
		var scale_base := float(patch.get("scale", 1.0))
		var macro_patch := patch.has("spacing")
		var first := center - radius
		var columns := ceili(radius.x * 2.0 / spacing)
		var rows := ceili(radius.y * 2.0 / spacing)
		var kinds: Array = patch.species
		for row in rows:
			for column in columns:
				var anchor := first + Vector2((column + .5) * spacing, (row + .5) * spacing)
				var candidates: Array[Vector2] = []
				if macro_patch:
					var cluster_count := int(patch.get("clusters", 1))
					for _tree in cluster_count:
						var spread := spacing * .42
						candidates.append(anchor + Vector2(rng.randf_range(-spread, spread), rng.randf_range(-spread, spread)))
				else:
					var jitter := minf(1.45, spacing * .16)
					candidates.append(anchor + Vector2(rng.randf_range(-jitter, jitter), rng.randf_range(-jitter, jitter)))
				for point: Vector2 in candidates:
					if ((point - center) / radius).length_squared() > .94:
						continue
					var height := Map.ground(point)
					if height < WATER_LEVEL + .95 or not _grove_ground_clear(point):
						continue
					var slope := Vector3(
						Map.sample(point - Vector2.RIGHT) - Map.sample(point + Vector2.RIGHT),
						2.0,
						Map.sample(point - Vector2.DOWN) - Map.sample(point + Vector2.DOWN)
					).normalized()
					if slope.y < .77:
						continue
					var kind := String(kinds[rng.randi_range(0, kinds.size() - 1)])
					var scale := scale_base * rng.randf_range(1.05, 1.68)
					var yaw := rng.randf_range(0.0, TAU)
					var frame := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale),
						Vector3(point.x, height - .045, point.y))
					if macro_patch:
						macro_stands[kind].append(frame)
						if rng.randi_range(0, 11) == 0:
							trunks.append({"position": frame * Vector3(0.07, 1.17, 0), "scale": scale})
					else:
						stands[kind].append(frame)
						trunks.append({"position": frame * Vector3(0.07, 1.17, 0), "scale": scale})
			var patch_progress := 0.38 + 0.34 * (float(patch_index) + float(row + 1) / rows) / patches.size()
			district_progress.emit(patch_progress)
			await get_tree().process_frame
	var root := Node3D.new()
	root.name = "HarborIslandGroves"
	add_child(root)
	var batch_specs: Array[Dictionary] = []
	for kind: String in stands:
		if stands[kind].is_empty():
			continue
		var species: Dictionary = Grove.species(kind)
		batch_specs.append({"kind":kind, "tier":"NearTrunk", "frames":stands[kind], "mesh":species.trunk,
			"paint":species.bark, "visible_from":0.0, "visible_to":43.0, "shadows":true, "chunk_size":28.0})
		batch_specs.append({"kind":kind, "tier":"NearCanopy", "frames":stands[kind], "mesh":species.crown,
			"paint":species.leaves, "visible_from":0.0, "visible_to":43.0, "shadows":true, "chunk_size":28.0})
		batch_specs.append({"kind":kind, "tier":"LeafSprigs", "frames":stands[kind], "mesh":species.sprigs,
			"paint":species.tips, "visible_from":0.0, "visible_to":35.0, "shadows":false, "chunk_size":28.0})
		batch_specs.append({"kind":kind, "tier":"FarTrunk", "frames":stands[kind], "mesh":species.trunk_far,
			"paint":species.bark, "visible_from":37.0, "visible_to":165.0, "shadows":false, "chunk_size":28.0})
		batch_specs.append({"kind":kind, "tier":"FarCanopy", "frames":stands[kind], "mesh":species.crown_far,
			"paint":species.leaves, "visible_from":37.0, "visible_to":165.0, "shadows":false, "chunk_size":28.0})
		if not macro_stands[kind].is_empty():
			batch_specs.append({"kind":kind, "tier":"MacroTrunk", "frames":macro_stands[kind], "mesh":species.trunk,
				"paint":species.bark, "visible_from":0.0, "visible_to":240.0, "shadows":true, "chunk_size":880.0})
			batch_specs.append({"kind":kind, "tier":"MacroCanopy", "frames":macro_stands[kind], "mesh":species.crown,
				"paint":species.leaves, "visible_from":0.0, "visible_to":240.0, "shadows":true, "chunk_size":880.0})
			batch_specs.append({"kind":kind, "tier":"MacroFarTrunk", "frames":macro_stands[kind], "mesh":species.trunk_far,
				"paint":species.bark, "visible_from":210.0, "visible_to":5000.0, "shadows":false, "chunk_size":880.0})
			batch_specs.append({"kind":kind, "tier":"MacroFarCanopy", "frames":macro_stands[kind], "mesh":species.crown_far,
				"paint":species.leaves, "visible_from":210.0, "visible_to":5000.0, "shadows":false, "chunk_size":880.0})
	for batch_index in batch_specs.size():
		var spec: Dictionary = batch_specs[batch_index]
		var span := .22 / maxf(1.0, float(batch_specs.size()))
		var start := .72 + span * batch_index
		await _add_grove_batches(root, spec.kind, spec.tier, spec.frames, spec.mesh, spec.paint,
			float(spec.visible_from), float(spec.visible_to), bool(spec.shadows), float(spec.chunk_size), start, span)
	var collision_root := StaticBody3D.new()
	collision_root.name = "HarborGroveTrunkCollisions"
	root.add_child(collision_root)
	for tree_index in trunks.size():
		var tree: Dictionary = trunks[tree_index]
		var scale: float = tree.scale
		var shape := CapsuleShape3D.new()
		shape.radius = .225 * scale
		shape.height = 2.6 * scale
		var collision := CollisionShape3D.new()
		collision.shape = shape
		collision.position = tree.position
		collision_root.add_child(collision)
		if (tree_index + 1) % 256 == 0:
			district_progress.emit(.94 + .06 * float(tree_index + 1) / trunks.size())
			await get_tree().process_frame

func _grove_ground_clear(point: Vector2) -> bool:
	if not Map.BOUNDS.grow(-5.0).has_point(point) or Map.on_bridge(point, 4.0) or Map.on_airfield_runway(point, 8.0):
		return false
	if point.distance_squared_to(Map.CORE_CENTER) <= 500.0 * 500.0:
		for edge: Array in Map.ROADS:
			var a: Vector2 = Map.JUNCTIONS[edge[0]]
			var b: Vector2 = Map.JUNCTIONS[edge[1]]
			var closest := Geometry2D.get_closest_point_to_segment(point, a, b)
			if point.distance_to(closest) < float(edge[2]) * .5 + 3.6:
				return false
	for route: Array in Map.MACRO_ROUTES:
		for index in route.size() - 1:
			var closest := Geometry2D.get_closest_point_to_segment(point, route[index], route[index + 1])
			if point.distance_to(closest) < 8.0:
				return false
	for footprint: Rect2 in buildings:
		if footprint.grow(3.0).has_point(point):
			return false
	return true

func _add_grove_batches(parent: Node3D, kind: String, tier: String, frames: Array,
		mesh: Mesh, paint: Material, visible_from: float, visible_to: float, casts_shadows: bool,
		chunk_size := 28.0, progress_start := 0.0, progress_span := 0.0) -> void:
	if mesh == null:
		return
	var chunks: Dictionary[Vector2i, Array] = {}
	var frame_count := maxi(1, frames.size())
	for frame_index in frames.size():
		var frame: Transform3D = frames[frame_index]
		var cell := Vector2i(floori(frame.origin.x / chunk_size), floori(frame.origin.z / chunk_size))
		if not chunks.has(cell):
			chunks[cell] = []
		chunks[cell].append(frame)
		if (frame_index + 1) % 2048 == 0:
			district_progress.emit(progress_start + progress_span * .45 * float(frame_index + 1) / frame_count)
			await get_tree().process_frame
	var batch_index := 0
	for cell: Vector2i in chunks:
		var transforms: Array = chunks[cell]
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = mesh
		multimesh.instance_count = transforms.size()
		for index in transforms.size():
			multimesh.set_instance_transform(index, transforms[index])
		var batch := MultiMeshInstance3D.new()
		batch.name = "%s_%s_%d_%d" % [kind, tier, cell.x, cell.y]
		batch.multimesh = multimesh
		batch.material_override = paint
		batch.extra_cull_margin = 2.0
		batch.visibility_range_begin = visible_from
		batch.visibility_range_begin_margin = 3.0 if visible_from > 0.0 else 0.0
		batch.visibility_range_end = visible_to
		batch.visibility_range_end_margin = 4.0
		if not casts_shadows:
			batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(batch)
		batch_index += 1
		if batch_index % 8 == 0 or batch_index == chunks.size():
			district_progress.emit(progress_start + progress_span * (.45 + .55 * float(batch_index) / chunks.size()))
			if batch_index % 8 == 0:
				await get_tree().process_frame

func _streetcar_stop() -> void:
	var point := Vector2(-9.5, -59.0)
	var base := Map.road_height(point)
	_box(Vector3(point.x, base + .13, point.y), Vector3(4.6, .24, 8.6), Color("9c8b77"), 0.0, true)
	_box(Vector3(point.x, base + 2.91, point.y), Vector3(4.8, .20, 3.15), Color("52746f"))
	for x in [point.x - 2.12, point.x + 2.12]:
		for z in [point.y - 1.28, point.y + 1.28]:
			_box(Vector3(x, base + 1.48, z), Vector3(.13, 2.75, .13), DARK, 0.0, true)
	_box(Vector3(point.x, base + 1.70, point.y - 1.25), Vector3(3.95, 1.75, .055), Color("426a70"))
	_box(Vector3(point.x, base + .75, point.y + .58), Vector3(2.3, .16, .43), Color("765d4b"))
	for x in [point.x - 1.02, point.x + 1.02]:
		_box(Vector3(x, base + .96, point.y + .58), Vector3(.11, .40, .45), DARK)
	_box(Vector3(point.x, base + 2.11, point.y + 1.55), Vector3(1.18, .94, .12), Color("274b52"))
	_sign("霓光电车站", Vector3(point.x, base + 2.21, point.y + 1.47), 22, PAINT)
	for rail_x in [-.86, .86]:
		for segment in 16:
			var z := -69.0 + float(segment) * 1.25
			var rail_point := Vector2(rail_x, z)
			_box(Vector3(rail_x, Map.road_height(rail_point) + .083, z),
				Vector3(.105, .035, 1.32), Color("78827c"))
	for sleeper in 10:
		var z := -68.0 + float(sleeper) * 1.85
		_box(Vector3(0.0, Map.road_height(Vector2(0.0, z)) + .069, z),
			Vector3(2.25, .025, .13), Color("80664f"))

func _build_northern_range() -> void:
	_trail_sign(Map.FOOTHILL_TRAIL[0], "北岭步道 · 徒步入口")
	_trail_sign(Map.FOOTHILL_TRAIL[3], "木岭观景台 →")
	_build_lookout(Map.FOOTHILL_TRAIL.back())

func _trail_sign(point: Vector2, caption: String) -> void:
	var ground := Map.ground(point)
	for side in [-0.74, 0.74]:
		_box(Vector3(point.x + side, ground + 0.86, point.y), Vector3(0.12, 1.72, 0.13), Color("665340"), 0.0, true)
		_box(Vector3(point.x + side, ground + 0.15, point.y), Vector3(0.36, 0.18, 0.36), Color("79644d"))
	_box(Vector3(point.x, ground + 1.44, point.y), Vector3(1.78, 0.64, 0.13), Color("755942"))
	_box(Vector3(point.x, ground + 1.42, point.y - 0.075), Vector3(1.64, 0.45, 0.024), Color("d3b77c"))
	_sign(caption, Vector3(point.x, ground + 1.35, point.y - 0.10), 23, Color("34443d"))

func _build_lookout(point: Vector2) -> void:
	var corners := [Vector2(-3.75, -2.85), Vector2(3.75, -2.85), Vector2(-3.75, 2.85), Vector2(3.75, 2.85)]
	var deck_y := -INF
	for corner: Vector2 in corners:
		deck_y = maxf(deck_y, Map.ground(point + corner))
	deck_y += 1.18
	var timber := Color("785c46")
	var bright_timber := Color("987653")
	for corner: Vector2 in corners:
		var at := point + corner
		var ground := Map.ground(at)
		var length := maxf(0.36, deck_y - ground - 0.24)
		_box(Vector3(at.x, ground + length * .5, at.y), Vector3(.23, length, .23), timber, 0.0, true)
	_box(Vector3(point.x, deck_y - .12, point.y), Vector3(8.18, .24, 6.32), timber, 0.0, true)
	for index in range(16):
		var x := point.x - 3.75 + float(index) * .50
		_box(Vector3(x, deck_y + .025, point.y), Vector3(.46, .055, 6.20), bright_timber if index % 3 == 0 else timber)
	for side: float in [-1.0, 1.0]:
		var edge_x := point.x + side * 3.94
		for z_offset in [-1.4, 0.0, 1.4, 2.8]:
			_box(Vector3(edge_x, deck_y + .66, point.y + z_offset), Vector3(.15, 1.28, .15), timber)
		for rail_y in [.48, 1.14]:
			_box(Vector3(edge_x, deck_y + rail_y, point.y + .7), Vector3(.11, .11, 4.40), bright_timber)
	for x_offset in [-2.8, -1.4, 0.0, 1.4, 2.8]:
		_box(Vector3(point.x + x_offset, deck_y + .66, point.y + 3.05), Vector3(.15, 1.28, .15), timber)
	_box(Vector3(point.x, deck_y + .48, point.y + 3.05), Vector3(5.95, .11, .11), bright_timber)
	_box(Vector3(point.x, deck_y + 1.14, point.y + 3.05), Vector3(5.95, .11, .11), bright_timber)
	_bench(Vector3(point.x, deck_y + .055, point.y + 1.65))
	_sign("木岭观景台", Vector3(point.x, deck_y + 2.08, point.y + 3.42), 34, Color("f1d6a1"))

func _airfield() -> void:
	var runway := Map.AIRFIELD_RUNWAY
	var left_x := runway.position.x
	var right_x := runway.end.x
	var north_z := runway.position.y
	var south_z := runway.end.y
	var rows := maxi(1, ceili(runway.size.y / Map.GRID))
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in rows:
		var z0 := north_z + float(row) * Map.GRID
		var z1 := minf(south_z, z0 + Map.GRID)
		var a := Vector2(left_x, z0)
		var b := Vector2(left_x, z1)
		var c := Vector2(right_x, z0)
		var d := Vector2(right_x, z1)
		for point in [a, b, c, c, b, d]:
			surface.set_color(ASPHALT.lightened(.035))
			surface.add_vertex(Vector3(point.x, Map.ground(point) + .048, point.y))
	surface.generate_normals()
	var mesh := surface.commit()
	var tarmac := MeshInstance3D.new()
	tarmac.name = "NorthBayRunwaySurface"
	tarmac.mesh = mesh
	tarmac.material_override = _vertex_surface()
	tarmac.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tarmac)
	# Like the streets, the runway is paint on Map.ground. Its raised mesh
	# would form a second collision edge across the wetland road.

	for side: float in [-1.0, 1.0]:
		var edge_x := 146.0 + side * 7.35
		for z in range(-133, -65, 8):
			var at := Vector2(edge_x, float(z))
			_box(Vector3(at.x, Map.ground(at) + .074, at.y), Vector3(.20, .024, 4.0), PAINT)
	for stripe in range(-3, 4):
		var at := Vector2(146.0 + stripe * 2.0, -136.2)
		_box(Vector3(at.x, Map.ground(at) + .078, at.y), Vector3(1.1, .028, .66), PAINT)
	for z in range(-126, -68, 8):
		var at := Vector2(146.0, float(z))
		_box(Vector3(at.x, Map.ground(at) + .078, at.y), Vector3(.22, .025, 3.2), Color("#e8dfbd"))

	_building(Vector2(171.0, -95.0), Vector3(24.0, 9.4, 20.0), Color("#c7b89a"), 2)
	_building(Vector2(188.0, -101.0), Vector3(11.0, 6.5, 13.0), Color("#9caca3"), 1)
	_sign("北湾飞行场", Vector3(168.0, 3.0, -107.0), 42, Color("#f3d69d"))
	for x in [132.0, 160.0]:
		for z in [-125.0, -83.0]:
			var base := Vector3(x, Map.ground(Vector2(x, z)), z)
			_box(base + Vector3.UP * 3.15, Vector3(.15, 6.3, .15), DARK)
			_box(base + Vector3.UP * 6.28, Vector3(.75, .12, .75), Color("#e8cf9a"))
			var flood := OmniLight3D.new()
			flood.name = "RunwayFloodlight"
			flood.position = base + Vector3.UP * 6.2
			flood.light_color = Color("#ffdba2")
			flood.light_energy = .0
			flood.omni_range = 24.0
			flood.shadow_enabled = false
			flood.hide()
			add_child(flood)
			_airfield_lights.append(flood)

func _streets() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for edge: Array in Map.ROADS:
		var a: Vector2 = Map.JUNCTIONS[edge[0]]
		var b: Vector2 = Map.JUNCTIONS[edge[1]]
		var width: float = edge[2]
		var span: bool = edge[0] == "bridge"
		_ribbon(surface, a, b, width - .20 if span else width + 1.2, CURB.darkened(.12), .033, span)
		_ribbon(surface, a, b, width - 1.1 if span else width, ASPHALT, .052, span)
		var tone := OCHRE if width >= 9.5 else PAINT
		var direction := a.direction_to(b)
		for i in range(5, floori(a.distance_to(b)) - 5, 6):
			var start := a + direction * i
			_ribbon(surface, start, start + direction * 2.6, .15, tone, .069)
	for key: String in Map.JUNCTIONS:
		var center: Vector2 = Map.JUNCTIONS[key]
		if key in ["bridge", "island_entry"]:
			continue
		var radius := 4.25
		for n in 20:
			surface.set_color(ASPHALT)
			surface.add_vertex(_road_point(center, .056))
			surface.set_color(ASPHALT)
			surface.add_vertex(_road_point(center + Vector2.from_angle(n * TAU / 20.0) * radius, .056))
			surface.set_color(ASPHALT)
			surface.add_vertex(_road_point(center + Vector2.from_angle((n + 1) * TAU / 20.0) * radius, .056))
	_crosswalk(surface, Map.JUNCTIONS.cargo_gate, 8.5, true)
	_crosswalk(surface, Map.JUNCTIONS.c_mid + Vector2(0, -5.4), 10.8, true)
	_crosswalk(surface, Map.JUNCTIONS.c_mid + Vector2(0, 5.4), 10.8, true)
	_crosswalk(surface, Map.JUNCTIONS.c_mid + Vector2(-5.4, 0), 12.0, false)
	_crosswalk(surface, Map.JUNCTIONS.c_mid + Vector2(5.4, 0), 12.0, false)
	surface.generate_normals()
	var streets := MeshInstance3D.new()
	streets.name = "CityRoads"
	streets.mesh = surface.commit()
	streets.material_override = _vertex_surface()
	streets.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(streets)
	_box(Vector3(0, .03, 17.45), Vector3(123, .06, 3.55), Color("c0aa93"))

func _crosswalk(surface: SurfaceTool, center: Vector2, road_width: float, across_x: bool) -> void:
	for stripe in range(-3, 4):
		var lane_offset := float(stripe) * .94
		var start: Vector2
		var finish: Vector2
		if across_x:
			start = Vector2(center.x - road_width * .5 + .6, center.y + lane_offset)
			finish = Vector2(center.x + road_width * .5 - .6, center.y + lane_offset)
		else:
			start = Vector2(center.x + lane_offset, center.y - road_width * .5 + .6)
			finish = Vector2(center.x + lane_offset, center.y + road_width * .5 - .6)
		_ribbon(surface, start, finish, .43, Color("e8e2cf"), .088)

func _road_point(point: Vector2, offset: float) -> Vector3:
	return Vector3(point.x, Map.road_height(point) + offset, point.y)

func _ribbon(surface: SurfaceTool, start: Vector2, finish: Vector2, width: float, tint: Color, offset: float, deck_surface := false) -> void:
	var side := start.direction_to(finish).orthogonal()
	var length_steps := maxi(1, ceili(start.distance_to(finish) / 1.5))
	var width_steps := maxi(1, ceili(width / 1.7))
	for i in length_steps:
		for j in width_steps:
			for corner: Vector2i in [Vector2i(0,0),Vector2i(0,1),Vector2i(1,0),Vector2i(1,0),Vector2i(0,1),Vector2i(1,1)]:
				var center := start.lerp(finish, float(i + corner.x) / length_steps)
				var point := center + side * ((float(j + corner.y) / width_steps - .5) * width)
				surface.set_color(tint)
				var h := Map.deck(point.y) if deck_surface else Map.road_height(point)
				surface.add_vertex(Vector3(point.x, h + offset, point.y))

func _build_bridge() -> void:
	var top := SurfaceTool.new()
	top.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ramp_start := Vector2(Map.BRIDGE_X, Map.BRIDGE_RAMP_START)
	_ribbon(top, ramp_start, Map.BRIDGE_END, Map.BRIDGE_WIDTH, Color("aab4ad"), 0.0, true)
	top.generate_normals()
	var span := MeshInstance3D.new()
	span.name = "TideBridgeDeck"
	span.mesh = top.commit()
	span.material_override = _vertex_surface()
	add_child(span)
	span.create_trimesh_collision()
	var rail := SurfaceTool.new()
	rail.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1, 1]:
		var edge := Vector2(side * (Map.BRIDGE_WIDTH * .5 - .31), 0)
		_ribbon(rail, Map.BRIDGE_START + edge, Map.BRIDGE_END + edge, .37, Color("bad3cf"), .76, true)
		var wall := StaticBody3D.new()
		wall.name = "TideBridgeRail"
		add_child(wall)
		for z in range(15, 103, 3):
			var h := Map.deck(z)
			var x := Map.BRIDGE_X + edge.x
			var shape := BoxShape3D.new()
			shape.size = Vector3(.30, 1.08, 3.1)
			var block := CollisionShape3D.new()
			block.shape = shape
			block.position = Vector3(x, h + .49, z)
			wall.add_child(block)
			_box(Vector3(x, h + .47, z), Vector3(.13, .94, .19), Color("567678"))
			var pitch := atan2(Map.deck(z + 1.5) - Map.deck(z - 1.5), 3.0)
			var rim := MeshInstance3D.new()
			var beam := BoxMesh.new()
			beam.size = Vector3(.22, .40, 3.04)
			rim.mesh = beam
			rim.material_override = _material(Color("7c9697"))
			rim.position = Vector3(Map.BRIDGE_X + side * (Map.BRIDGE_WIDTH * .5 - .11), h - .21, z)
			rim.rotation.x = -pitch
			add_child(rim)
	for z: float in Map.BRIDGE_PIER_Z:
		var upper := Map.deck(z)
		var foot := ground_height(z, Map.BRIDGE_X)
		for x: float in [Map.BRIDGE_X - 3.5, Map.BRIDGE_X + 3.5]:
			_box(Vector3(x, (upper + foot) * .5 - .17, z), Vector3(1.05, upper - foot, 1.4), Color("859997"), 0.0, true)
		_box(Vector3(Map.BRIDGE_X, upper - .59, z), Vector3(10.35, .42, 1.34), Color("6a8181"), 0.0, true)
	rail.generate_normals()
	var rail_cap := MeshInstance3D.new()
	rail_cap.name = "TideBridgeCoping"
	rail_cap.mesh = rail.commit()
	rail_cap.material_override = _vertex_surface()
	add_child(rail_cap)
	for z in range(20, 103, 14):
		for side in [-1.0, 1.0]:
			var point := Vector3(Map.BRIDGE_X + side * (Map.BRIDGE_WIDTH * .5 - .38), Map.deck(z) + .83, z)
			_night_fixture(point, Vector3(.20, .14, .55))
	_sign("潮湾跨海桥", Vector3(Map.BRIDGE_X - 3.95, 2.35, 16.1), 44, PAINT, PI)

func _outer_districts() -> void:
	for detail: Array in [
		[Vector2(-26,-81),Vector3(16,21,20),Color("c7ac8a"),6,"海滨急救站"],
		[Vector2(23,-78),Vector3(16,26,19),Color("91a9aa"),8,"潮汐公寓"],
		[Vector2(-20,-118),Vector3(17,17,20),Color("c38978"),5,"滨海旅店"],
		[Vector2(-98,-44),Vector3(18,9,12),Color("e0bc9a"),3,"金沙湾商铺"],
		[Vector2(-151,-39),Vector3(20,11,13),Color("9ab4ab"),3,"海岸茶屋"],
		[Vector2(-170,-3),Vector3(13,8,12),Color("d9a890"),2,"货港补给店"],
		[Vector2(107,132),Vector3(12,8,11),Color("ccaa93"),2,"渔村食堂"],
		[Vector2(91,125),Vector3(10,7,9),Color("94b3a8"),2,"渔具铺"],
		[Vector2(88,137),Vector3(9,6,10),Color("d9b994"),2,"海岛民居"],
	]:
		_building(detail[0],detail[1],detail[2],detail[3],String(detail[4]))
	_sign("海滨急救站", Vector3(-26, Map.ground(Vector2(-26,-69)) + 3.4, -69.0), 34, Color("#e8d7b3"))
	_art_deco_hotel()
	for point: Vector2 in [Vector2(-158,13),Vector2(-143,11),Vector2(-117,13),Vector2(-102,16),
		Vector2(82,151),Vector2(99,165),Vector2(123,148),Vector2(133,137),Vector2(112,99),
		Vector2(56,117),Vector2(70,133),Vector2(86,102),Vector2(90,142),Vector2(110,143),Vector2(117,129),
		Vector2(138,141),Vector2(74,151),Vector2(130,151)]:
		_palm(_road_point(point, 0))
	_sign("观潮车站", Vector3(-20, 3.8, -107.8), 48, PAINT)
	_sign("金沙湾", Vector3(-157, 2.5, 4.6), 43, PAINT, -.2)
	_sign("芦汀湿地", Vector3(136, 2.5, -55.2), 43, PAINT, PI)
	_sign("海岛码头", Vector3(53, 2.05, 108.4), 43, PAINT, -PI * .5)
	_sign("海岛渔村", Vector3(95, 2.7, 107.2), 36, Color("f0d7a8"))
	_sign("湿地栈道", Vector3(190, 2.4, -28.0), 34, Color("d7e0c3"), PI * .5)
	_build_island_quay()
	_lighthouse(Vector2(116, 152))
	_wetland_shore()

func _art_deco_hotel() -> void:
	var point := Vector2(27, -115)
	var ground := Map.ground(point)
	var tint := Color("b9b8aa")
	var height := 32.0
	var width := 17.0
	var depth := 20.0
	var dimensions := Vector3(width, height, depth)
	_hotel_shell(point, dimensions, tint, 9, 3.5)
	_hotel_lobby(point, ground, dimensions)
	for x_offset in [-7.25, -4.8, -2.4, 0.0, 2.4, 4.8, 7.25]:
		for side in [-1.0, 1.0]:
			_box(Vector3(point.x + x_offset, ground + 16.2, point.y + side * (depth * .5 + .10)),
				Vector3(.20, 28.4, .20), Color("d8c9a8"))
	for level in [10.4, 20.7, 30.9]:
		_box(Vector3(point.x, ground + level, point.y - depth * .5 - .17), Vector3(width + .26, .18, .16), Color("d9c7a2"))
		_box(Vector3(point.x, ground + level, point.y + depth * .5 + .17), Vector3(width + .26, .18, .16), Color("d9c7a2"))
	_box(Vector3(point.x, ground + 33.8, point.y), Vector3(14.2, 3.6, 16.8), Color("a8a99f"))
	_box(Vector3(point.x, ground + 37.2, point.y), Vector3(9.2, 3.6, 11.2), Color("c1b99f"))
	_box(Vector3(point.x, ground + 40.1, point.y), Vector3(5.2, 2.2, 6.0), Color("a6a79e"))
	_box(Vector3(point.x, ground + 42.0, point.y), Vector3(.38, 2.2, .38), Color("c8a76c"))
	_hotel_doors(point, ground, depth, 3.5, 3.15)
	_sign("潮汐大酒店", Vector3(point.x, ground + 7.5, point.y + depth * .5 + .25), 34, Color("f0d8a3"))

func _hotel_shell(point: Vector2, dimensions: Vector3, tint: Color, floors: int, door_width: float) -> void:
	var width := dimensions.x
	var height := dimensions.y
	var depth := dimensions.z
	var wall := 0.42
	var origin := Vector3(point.x, Map.ground(point), point.y)
	buildings.append(Rect2(point - Vector2(width, depth) * .5, Vector2(width, depth)))
	_box(origin + Vector3(0, height * .5, -depth * .5 + wall * .5), Vector3(width, height, wall), tint, 0.0, true)
	for side in [-1.0, 1.0]:
		_box(origin + Vector3(side * (width * .5 - wall * .5), height * .5, 0),
			Vector3(wall, height, depth), tint, 0.0, true)
	var front_width := (width - door_width) * .5
	for side: float in [-1.0, 1.0]:
		var section_width := front_width
		var section_x := side * (door_width * .5 + section_width * .5)
		_box(origin + Vector3(section_x, 1.675, depth * .5 - wall * .5),
			Vector3(section_width, 3.35, wall), tint, 0.0, true)
	_box(origin + Vector3(0, (height + 3.35) * .5, depth * .5 - wall * .5),
		Vector3(width, height - 3.35, wall), tint, 0.0, true)
	for floor_number in floors:
		var level := (floor_number + .66) * (height / floors)
		for side in [-1.0, 1.0]:
			_hotel_facade_face(origin, width, depth, level, 0.0, side, floor_number, door_width)
			_hotel_facade_face(origin, depth, width, level, PI * .5, side, floor_number, 0.0)
	_box(origin + Vector3.UP * (height + .05), Vector3(width + .46, .25, depth + .46), tint.lightened(.18))
	_box(origin + Vector3.UP * (height + .34), Vector3(width * .86, .25, depth * .86), DARK)
	_box(origin + Vector3(width * .19, height + .70, -depth * .18), Vector3(2.95, 1.1, 2.04), tint.darkened(.16))
	_box(origin + Vector3(width * .22, height + 1.64, -depth * .18), Vector3(.09, 1.8, .09), DARK)

func _hotel_facade_face(origin: Vector3, width: float, depth: float, level: float, angle: float,
		facing_side: float, floor_number: int, door_width: float) -> void:
	var count := maxi(3, floori(width / 2.15))
	for cell in count:
		var x := (float(cell) + .5) * (width / count) - width * .5
		if angle == 0.0 and facing_side > 0.0 and floor_number == 0 and absf(x) < door_width * .5 + width / count * .32:
			continue
		var center := origin + Vector3(x, level, facing_side * (depth * .5 + .03)).rotated(Vector3.UP, angle)
		var glass := WINDOW_LIT if (cell + floor_number * 2) % 5 == 0 else WINDOW
		_box(center, Vector3(width / count * .62, 1.42, .08), glass, angle)
		_box(center - Vector3.UP * .62, Vector3(width / count * .72, .10, .18), DARK, angle)
	var strip := origin + Vector3(0, level + 1.03, facing_side * (depth * .5 + .07)).rotated(Vector3.UP, angle)
	_box(strip, Vector3(width, .07, .16), CURB, angle)

func _hotel_lobby(point: Vector2, ground: float, dimensions: Vector3) -> void:
	_box(Vector3(point.x, ground + .14, point.y), Vector3(dimensions.x - .8, .28, dimensions.z - .8), Color("d7c9ad"), 0.0, true)
	var lobby_light := OmniLight3D.new()
	lobby_light.light_color = Color("#ffe2b5")
	lobby_light.light_energy = 1.15
	lobby_light.omni_range = 13.0
	lobby_light.shadow_enabled = false
	lobby_light.position = Vector3(point.x, ground + 3.15, point.y - 1.0)
	add_child(lobby_light)
	for x in range(-7, 8, 2):
		_box(Vector3(point.x + x, ground + .286, point.y), Vector3(.035, .012, dimensions.z - 1.2), Color("b4a68f"))
	for z in range(-8, 9, 2):
		_box(Vector3(point.x, ground + .288, point.y + z), Vector3(dimensions.x - 1.2, .012, .035), Color("b4a68f"))
	_box(Vector3(point.x, ground + 1.04, point.y - 4.4), Vector3(5.2, 1.36, .82), Color("725849"), 0.0, true)
	_box(Vector3(point.x, ground + 1.75, point.y - 4.4), Vector3(5.5, .12, .98), Color("d0b783"))
	_box(Vector3(point.x, ground + 2.2, point.y - 4.4), Vector3(1.6, .46, .06), Color("41656a"))
	_sign("潮汐大酒店 · 前台", Vector3(point.x, ground + 2.18, point.y - 4.45), 20, Color("f5e1bb"))
	for side in [-1.0, 1.0]:
		var seat := Vector3(point.x + side * 5.5, ground + .52, point.y + 1.8)
		_box(seat, Vector3(2.4, .26, .88), Color("637b77"), side * .12, true)
		_box(seat + Vector3.UP * .48, Vector3(2.4, .72, .18), Color("8c9b89"), side * .12, true)
		_box(Vector3(point.x + side * 7.0, ground + .65, point.y - 6.5), Vector3(.74, 1.3, .74), Color("a67e5c"), 0.0, true)
		_box(Vector3(point.x + side * 7.0, ground + 1.45, point.y - 6.5), Vector3(1.18, .38, 1.18), GRASS)
	for x in [-4.6, 0.0, 4.6]:
		_box(Vector3(point.x + x, ground + 3.12, point.y - 1.0), Vector3(.10, .48, .10), Color("a68053"))
		_box(Vector3(point.x + x, ground + 2.82, point.y - 1.0), Vector3(.72, .18, .72), Color("f3d494"))

func _hotel_doors(point: Vector2, ground: float, depth: float, width: float, height: float) -> void:
	var front_z := point.y + depth * .5 + .035
	for side in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.position = Vector3(point.x + side * width * .5, ground + height * .5, front_z)
		add_child(pivot)
		var leaf_width := width * .5
		var leaf := MeshInstance3D.new()
		var panel := BoxMesh.new()
		panel.size = Vector3(leaf_width, height, .16)
		leaf.mesh = panel
		leaf.position.x = -side * leaf_width * .5
		leaf.material_override = _material(Color("#674b3f"))
		pivot.add_child(leaf)
		var inset := MeshInstance3D.new()
		var inset_mesh := BoxMesh.new()
		inset_mesh.size = Vector3(leaf_width * .62, height * .66, .035)
		inset.mesh = inset_mesh
		inset.position = leaf.position + Vector3(0, .02, -.095)
		inset.material_override = _material(Color("#9c7354"))
		pivot.add_child(inset)
		var body := StaticBody3D.new()
		body.position = leaf.position
		var shape := BoxShape3D.new()
		shape.size = panel.size
		var collision := CollisionShape3D.new()
		collision.shape = shape
		body.add_child(collision)
		pivot.add_child(body)
		_hotel_door_pivots.append(pivot)
	for side in [-1.0, 1.0]:
		_box(Vector3(point.x + side * (width * .5 + .24), ground + height * .5, front_z),
			Vector3(.34, height + .4, .38), Color("#d5c2a2"), 0.0, true)
	_box(Vector3(point.x, ground + height + .18, front_z), Vector3(width + .82, .34, .4), Color("#d5c2a2"), 0.0, true)

func set_hotel_door_open(open: bool) -> void:
	for index in _hotel_door_pivots.size():
		var pivot := _hotel_door_pivots[index]
		if not is_instance_valid(pivot):
			continue
		var side := -1.0 if index == 0 else 1.0
		var target := -side * 1.28 if open else 0.0
		var tween := create_tween()
		tween.tween_property(pivot, "rotation:y", target, .34).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func _port_azure() -> void:
	# A compact working harbor district: freight yard, warehouse, crane and a walkable sea pier.
	var warehouse_ground := Map.ground(Vector2(-199, -16))
	_building(Vector2(-199, -16), Vector3(13, 10, 18), Color("9ba7a1"), 1, "碧湾货运仓库")
	for warehouse_door_z in [-21.0, -12.0]:
		_box(Vector3(-192.37, warehouse_ground + 2.45, warehouse_door_z), Vector3(.12, 4.1, 3.35), Color("5c6866"))
		_box(Vector3(-192.26, warehouse_ground + 2.50, warehouse_door_z), Vector3(.08, 3.72, 2.94), Color("bdc2b5"))
		for rib_index in range(5):
			_box(Vector3(-192.19, warehouse_ground + .78 + rib_index * .71, warehouse_door_z), Vector3(.035, .055, 2.84), Color("87938e"))
	_box(Vector3(-192.19, warehouse_ground + 4.68, -16.5), Vector3(.05, .20, 7.3), Color("566568"))
	_sign("碧湾货运港", Vector3(-191.85, warehouse_ground + 6.2, -16), 38, Color("f2d59c"), -PI * .5)

	# A hardstand pad and marked loading bays make the area read as a port at driving height.
	var yard_ground := Map.ground(Vector2(-198, 2))
	_box(Vector3(-198, yard_ground + .025, 2), Vector3(13.2, .05, 22.0), Color("9b9b8e"))
	for bay_z in [-7.0, -2.0, 3.0, 8.0]:
		_box(Vector3(-192.25, yard_ground + .065, bay_z), Vector3(.09, .025, 3.5), Color("e6d6a9"))
	for yard_line_x in [-203.4, -200.0, -196.6, -193.2]:
		_box(Vector3(yard_line_x, yard_ground + .068, 1.4), Vector3(.065, .025, 12.8), Color("d9d1b8"))
	_box(Vector3(-197.5, yard_ground + .084, -9.15), Vector3(8.6, .03, .20), Color("dcaa62"))
	_sign("货柜堆场", Vector3(-194.1, yard_ground + 2.35, 11.2), 28, Color("f0dba9"), PI)

	for container_row: Array in [
		[Vector3(-201.0, 0, -3.0), Color("718b8b")],
		[Vector3(-197.7, 0, -3.0), Color("b77b5e")],
		[Vector3(-201.0, 0, 4.0), Color("c19a64")],
		[Vector3(-197.7, 0, 4.0), Color("66888b")],
	]:
		_freight_container(container_row[0], container_row[1])

	# The project crane and timber freight prop give the yard a recognizable skyline.
	Landmark.place(self, GANTRY_CRANE, Vector3(-199.2, yard_ground + .02, 12.5), PI * .5, .88)
	Landmark.place(self, FREIGHT_CASE, Vector3(-194.2, yard_ground + .08, 8.5), 0.0, 1.0)
	Landmark.place(self, FREIGHT_CASE, Vector3(-194.0, yard_ground + 1.54, 8.5), .08, .88)

	# Timber deck with a continuous collision surface joins the shore to the mooring berth.
	var pier := StaticBody3D.new()
	pier.name = "CargoBerthWalkway"
	add_child(pier)
	var deck_shape := BoxShape3D.new()
	deck_shape.size = Vector3(8.2, .34, 20.0)
	var deck_collision := CollisionShape3D.new()
	deck_collision.shape = deck_shape
	deck_collision.position = Vector3(-187, .10, 32.8)
	pier.add_child(deck_collision)
	_box(Vector3(-187, .10, 32.8), Vector3(8.2, .34, 20.0), Color("967b60"))
	for z in range(23, 43):
		_box(Vector3(-187, .275, float(z)), Vector3(8.0, .025, .075), Color("b89b78" if z % 2 == 0 else "a98a69"))
	for pier_side: float in [-1.0, 1.0]:
		var pier_x := -187.0 + pier_side * 3.82
		for pile_z in range(24, 44, 4):
			_box(Vector3(pier_x, -.98, float(pile_z)), Vector3(.27, 2.5, .27), DARK, 0.0, true)
			_box(Vector3(pier_x, .75, float(pile_z)), Vector3(.19, 1.0, .19), Color("725f4e"), 0.0, true)
		for rail_z in range(26, 43, 4):
			_box(Vector3(pier_x, 1.08, float(rail_z) + 2), Vector3(.11, .12, 4.0), Color("6c7770"))
	for bollard_x in [-190.25, -183.75]:
		_box(Vector3(bollard_x, .47, 43.2), Vector3(.48, .45, .48), Color("a86f4e"), 0.0, true)
	for shore_post_x in [-189.4, -184.6]:
		_box(Vector3(shore_post_x, .20, 20.7), Vector3(.30, .40, .30), Color("586f70"), 0.0, true)
	_sign("碧湾货运泊位", Vector3(-187, 3.4, 22.0), 29, Color("f2d59c"))

func _freight_container(ground_point: Vector3, tint: Color) -> void:
	var base := Vector3(ground_point.x, Map.ground(Vector2(ground_point.x, ground_point.z)), ground_point.z)
	var width := 2.78
	var height := 2.58
	var length := 6.1
	_box(base + Vector3.UP * (height * .5), Vector3(width, height, length), tint, 0.0, true)
	for side: float in [-1.0, 1.0]:
		var side_x := base.x + side * (width * .5 + .035)
		for z_offset in range(-27, 28, 6):
			_box(Vector3(side_x, base.y + 1.3, base.z + float(z_offset) * .1), Vector3(.075, 2.34, .095), tint.lightened(.12))
		for y in [.22, 2.37]:
			_box(Vector3(side_x, base.y + y, base.z), Vector3(.10, .09, length - .12), tint.darkened(.11))
	for x_offset in [-1.27, 1.27]:
		_box(Vector3(base.x + x_offset, base.y + 1.3, base.z + length * .5 + .055), Vector3(.12, 2.54, .15), tint.lightened(.16))
	for rib in range(6):
		var front_x := base.x - 1.02 + rib * .408
		_box(Vector3(front_x, base.y + 1.3, base.z + length * .5 + .06), Vector3(.055, 2.26, .06), tint.lightened(.10))
	_box(Vector3(base.x, base.y + .16, base.z + length * .5 + .09), Vector3(1.1, .10, .035), Color("e6d0a4"))

func _build_island_quay() -> void:
	var dock := StaticBody3D.new()
	dock.name = "IslandQuay"
	add_child(dock)
	var center := Map.ISLAND_QUAY.get_center()
	_box(Vector3(center.x, -.13, center.y), Vector3(Map.ISLAND_QUAY.size.x, .42, Map.ISLAND_QUAY.size.y), Color("957761"), 0.0, true)
	for i in 20:
		_box(Vector3(45.5 + i * .72, .091, 106.3), Vector3(.035, .014, 4.9), Color("665a4f"))
	var ramp := SurfaceTool.new()
	ramp.begin(Mesh.PRIMITIVE_TRIANGLES)
	for point: Vector3 in [Vector3(59,.081,103.9),Vector3(64,.74,103.9),Vector3(59,.081,108.75),
		Vector3(64,.74,103.9),Vector3(64,.74,108.75),Vector3(59,.081,108.75)]:
		ramp.add_vertex(point)
	ramp.generate_normals()
	var walkway := MeshInstance3D.new()
	walkway.mesh = ramp.commit()
	walkway.material_override = _material(Color("997e64"))
	dock.add_child(walkway)
	walkway.create_trimesh_collision()
	for x: float in [45.5,51.5,57.5]:
		_box(Vector3(x, -.79, 103.95), Vector3(.26, 2.5, .26), DARK, 0, true)
		_box(Vector3(x, .16, 108.65), Vector3(.30, .54, .30), DARK)
		_night_fixture(Vector3(x, .54, 103.95), Vector3(.23, .16, .23))

func _lighthouse(point: Vector2) -> void:
	var foot := _road_point(point, 0)
	for i in 5:
		var beacon := MeshInstance3D.new()
		var ring := CylinderMesh.new()
		ring.radial_segments = 24
		ring.top_radius = 1.57 - i * .13
		ring.bottom_radius = ring.top_radius + .16
		ring.height = 1.68
		beacon.mesh = ring
		beacon.material_override = _material(Color("e5d6bb") if i % 2 == 0 else Color("8e5550"))
		beacon.position = foot + Vector3.UP * (i * 1.65 + .84)
		add_child(beacon)
	_barrier(foot + Vector3.UP * 3.85, Vector3(2.7, 7.7, 2.7))
	_box(foot + Vector3.UP * 8.96, Vector3(2.38, 1.45, 2.38), Color("90c0ba"))
	_box(foot + Vector3.UP * 9.74, Vector3(2.95, .19, 2.95), DARK)
	_box(foot + Vector3.UP * 10.15, Vector3(1.72, .70, 1.72), Color("a6584d"), PI * .25)
	var lens := MeshInstance3D.new()
	var lens_mesh := SphereMesh.new()
	lens_mesh.radius = .22
	lens_mesh.height = .44
	lens.mesh = lens_mesh
	_lighthouse_lens_material = StandardMaterial3D.new()
	_lighthouse_lens_material.albedo_color = Color("d7fff0")
	_lighthouse_lens_material.emission_enabled = true
	_lighthouse_lens_material.emission = Color("8ffff0")
	_lighthouse_lens_material.emission_energy_multiplier = 0.0
	lens.material_override = _lighthouse_lens_material
	lens.position = foot + Vector3.UP * 9.0
	add_child(lens)
	_lighthouse_beam = SpotLight3D.new()
	_lighthouse_beam.name = "RotatingLighthouseBeacon"
	_lighthouse_beam.light_color = Color("b7fff3")
	_lighthouse_beam.light_energy = 0.0
	_lighthouse_beam.spot_range = 170.0
	_lighthouse_beam.spot_angle = 12.0
	_lighthouse_beam.shadow_enabled = false
	_lighthouse_beam.position = foot + Vector3.UP * 9.0
	add_child(_lighthouse_beam)
	_lighthouse_glow = OmniLight3D.new()
	_lighthouse_glow.name = "LighthouseLanternGlow"
	_lighthouse_glow.light_color = Color("8ffff0")
	_lighthouse_glow.light_energy = 0.0
	_lighthouse_glow.omni_range = 12.0
	_lighthouse_glow.shadow_enabled = false
	_lighthouse_glow.position = foot + Vector3.UP * 9.0
	add_child(_lighthouse_glow)

func _wetland_shore() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 340211
	for pool: Vector3 in Map.WETLAND_POOLS:
		for j in 47:
			var point := Vector2(pool.x, pool.y) + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(pool.z * .76, pool.z * 1.13)
			var root := _road_point(point, 0)
			if root.y < WATER_LEVEL - .25 or root.y > -.14:
				continue
			for i in 3:
				var height := rng.randf_range(.38, .82)
				_box(root + Vector3(rng.randf_range(-.23,.23), height * .48, rng.randf_range(-.23,.23)),
					Vector3(.052, height, .052), Color("84915c"), rng.randf() * TAU)

func _plaza() -> void:
	_box(Vector3(-23, 0.02, -0.65), Vector3(24, 0.04, 12.0), Color("#9c9b84"))
	for x in range(-34, -11, 2):
		_box(Vector3(float(x), 0.052, -0.65), Vector3(0.028, 0.015, 11.8), Color("#b8ad96"))
	for z in range(-6, 6, 2):
		_box(Vector3(-23, 0.052, float(z)), Vector3(23.8, 0.015, 0.028), Color("#b8ad96"))
	var center := Vector3(-22.5, 0.065, -0.85)
	for index in 32:
		var angle := TAU * (float(index) + 0.5) / 32.0
		var position := center + Vector3(sin(angle), 0, cos(angle)) * 4.55
		_box(position, Vector3(0.90, 0.025, 0.08), OCHRE, angle)
	for x in [-32.0, -14.0]:
		_box(Vector3(x, 0.19, -5.0), Vector3(4.6, 0.38, 1.9), Color("#776d5e"), 0.0, true)
		_box(Vector3(x, 0.41, -5.0), Vector3(4.35, 0.09, 1.64), GRASS)
		_palm(Vector3(x, 0.37, -5.0))
	_sign("码头广场", Vector3(-23.0, 2.25, -6.4), 53, PAINT)
	_box(Vector3(-23, 2.25, -6.5), Vector3(4.8, 0.78, 0.16), DARK)
	for x in [-25.0, -21.0]:
		_box(Vector3(x, 1.1, -6.5), Vector3(0.09, 2.2, 0.09), DARK)
		_night_fixture(Vector3(x, 1.79, -6.38), Vector3(.18, .23, .14))

func _building(point: Vector2, dimension: Vector3, tint: Color, floors: int, title := "临海住家") -> void:
	var footprint := Vector2(dimension.x, dimension.z)
	buildings.append(Rect2(point - footprint * 0.5, footprint))
	var height := dimension.y
	var width := dimension.x
	var depth := dimension.z
	var wall := 0.48
	var doorway := 2.4
	var origin := Vector3(point.x, Map.ground(point), point.y)
	# Keep an actual walkable room behind every street entrance. Build the
	# exterior as collidable wall sections around a door-sized opening.
	_box(origin + Vector3(0, .12, 0), Vector3(width - wall, .24, depth - wall), tint.lightened(.22), 0.0, true)
	_box(origin + Vector3(0, height * .5, -depth * .5 + wall * .5), Vector3(width, height, wall), tint, 0.0, true)
	for side: float in [-1.0, 1.0]:
		_box(origin + Vector3(side * (width * .5 - wall * .5), height * .5, 0), Vector3(wall, height, depth), tint, 0.0, true)
	var front_z := depth * .5 - wall * .5
	var side_width := (width - doorway) * .5
	for side: float in [-1.0, 1.0]:
		_box(origin + Vector3(side * (doorway * .5 + side_width * .5), height * .5, front_z),
			Vector3(side_width, height, wall), tint, 0.0, true)
	if height > 2.42:
		_box(origin + Vector3(0, (height + 2.42) * .5, front_z), Vector3(doorway, height - 2.42, wall), tint, 0.0, true)
	_box(origin + Vector3.UP * (height + 0.05), Vector3(dimension.x + 0.46, 0.25, dimension.z + 0.46), tint.lightened(0.18))
	_box(origin + Vector3.UP * (height + 0.34), Vector3(dimension.x * 0.86, 0.25, dimension.z * 0.86), DARK)
	_box(origin + Vector3(dimension.x * 0.19, height + 0.70, -dimension.z * 0.18), Vector3(2.95, 1.1, 2.04), tint.darkened(0.16))
	_box(origin + Vector3(dimension.x * 0.22, height + 1.64, -dimension.z * 0.18), Vector3(0.09, 1.8, 0.09), DARK)
	for floor_number in floors:
		var level := (floor_number + 0.66) * (height / floors)
		_facade(origin, dimension.x, dimension.z, level, 0.0, floor_number)
		_facade(origin, dimension.z, dimension.x, level, PI * 0.5, floor_number)
	_add_room_door(origin, width, depth, doorway, 2.42)
	_box(origin + Vector3(0, 2.49, dimension.z * 0.5 + 0.71), Vector3(3.65, 0.17, 1.48), TEAL)
	_night_fixture(origin + Vector3(0, 2.35, dimension.z * .5 + 1.11), Vector3(.94, .11, .18))
	_sign(title, origin + Vector3(0, 3.18, depth * .5 + .10), 14, Color("#f5e4c7"))
	for side in [-1.0, 1.0]:
		_box(origin + Vector3(side * (dimension.x * 0.5 - 0.35), 0.20, dimension.z * 0.5 + 0.46),
			Vector3(0.64, 0.40, 0.85), DARK)
	_room_furnishings(origin, width, height, depth, tint, title)
	var id := "harbor_room_%02d" % room_entries.size()
	var outside := Vector3(point.x, Map.road_height(Vector2(point.x, point.y + depth * .5 + 2.25)) + .06, point.y + depth * .5 + 2.25)
	var inside := Vector3(point.x, origin.y + .25, point.y + depth * .5 - 3.0)
	room_entries.append({"id":id, "title":title, "outside":outside, "inside":inside,
		"exit":outside, "center":Vector3(point.x, origin.y, point.y), "ground":origin.y})
	_build_room_door_leaves(id, origin, doorway, 2.42, depth * .5 + .035)

func _room_furnishings(origin: Vector3, width: float, height: float, depth: float, tint: Color, title: String) -> void:
	var room_light := OmniLight3D.new()
	room_light.name = "RoomLight_" + title
	room_light.light_color = Color("ffe3ba")
	room_light.light_energy = 0.85
	room_light.omni_range = 8.2
	room_light.shadow_enabled = false
	room_light.position = origin + Vector3(0, minf(height - .45, 3.2), 0)
	room_light.hide()
	add_child(room_light)
	var counter_width := minf(4.6, width * .52)
	var counter_z := -depth * .20
	_box(origin + Vector3(0, .78, counter_z), Vector3(counter_width, 1.32, .78), tint.darkened(.32), 0.0, true)
	_box(origin + Vector3(0, 1.48, counter_z), Vector3(counter_width + .12, .12, .88), Color("#d7c4a4"))
	for side in [-1.0, 1.0]:
		var shelf_x := side * (width * .5 - .75)
		_box(origin + Vector3(shelf_x, 1.3, -depth * .12), Vector3(.22, 2.3, depth * .50), tint.darkened(.26), 0.0, true)
		for level in [0.58, 1.2, 1.82]:
			_box(origin + Vector3(shelf_x - side * .16, level, -depth * .12), Vector3(.34, .075, depth * .45), Color("#c2a47d"))
	for x in [-.8, 0.0, .8]:
		_box(origin + Vector3(x, 1.68, 1.05), Vector3(.24, .24, .24), Color("#dcb979"))
	var light_fixture := OmniLight3D.new()
	light_fixture.name = "ShopCounterGlow_" + title
	light_fixture.light_color = Color("ffd6a2")
	light_fixture.light_energy = .42
	light_fixture.omni_range = 4.5
	light_fixture.shadow_enabled = false
	light_fixture.position = origin + Vector3(0, 2.25, .2)
	light_fixture.hide()
	add_child(light_fixture)
	_room_lights["harbor_room_%02d" % room_entries.size()] = room_light
	_room_lights["harbor_room_%02d_counter" % room_entries.size()] = light_fixture

func _add_room_door(origin: Vector3, width: float, depth: float, doorway: float, door_height: float) -> void:
	for side: float in [-1.0, 1.0]:
		_box(origin + Vector3(side * (doorway * .5 + .20), door_height * .5, depth * .5 + .08),
			Vector3(.28, door_height + .28, .32), Color("#d5c2a2"), 0.0, true)
	_box(origin + Vector3(0, door_height + .12, depth * .5 + .08), Vector3(doorway + .68, .28, .32), Color("#d5c2a2"), 0.0, true)

func _build_room_door_leaves(id: String, origin: Vector3, width: float, height: float, front_z: float) -> void:
	var pivots: Array[Node3D] = []
	for side: float in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.name = "DoorPivot_" + id
		pivot.position = origin + Vector3(side * width * .5, height * .5, front_z)
		add_child(pivot)
		var leaf := MeshInstance3D.new()
		var panel := BoxMesh.new()
		panel.size = Vector3(width * .5, height, .14)
		leaf.mesh = panel
		leaf.position.x = -side * width * .25
		leaf.material_override = _material(Color("#775543"))
		pivot.add_child(leaf)
		var inset := MeshInstance3D.new()
		var inset_mesh := BoxMesh.new()
		inset_mesh.size = Vector3(width * .30, height * .66, .035)
		inset.mesh = inset_mesh
		inset.position = leaf.position + Vector3(0, 0, -.082)
		inset.material_override = _material(Color("#aa8060"))
		pivot.add_child(inset)
		var handle := MeshInstance3D.new()
		var knob := SphereMesh.new()
		knob.radius = .055
		knob.height = .11
		handle.mesh = knob
		handle.position = Vector3(-side * .11, 0, -.11)
		handle.material_override = _material(Color("#e0bd72"))
		pivot.add_child(handle)
		var body := StaticBody3D.new()
		body.position = leaf.position
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = panel.size
		collision.shape = shape
		body.add_child(collision)
		pivot.add_child(body)
		pivots.append(pivot)
	_room_door_pivots[id] = pivots

func set_room_door_open(id: String, open: bool) -> void:
	var pivots: Array = _room_door_pivots.get(id, [])
	for index in pivots.size():
		var pivot := pivots[index] as Node3D
		if not is_instance_valid(pivot):
			continue
		var side := -1.0 if index == 0 else 1.0
		var target := -side * 1.28 if open else 0.0
		var tween := create_tween()
		tween.tween_property(pivot, "rotation:y", target, .34).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	for key: String in [id, id + "_counter"]:
		if _room_lights.has(key):
			_room_lights[key].visible = open

func _facade(origin: Vector3, width: float, depth: float, level: float, angle: float, floor_number: int) -> void:
	var count := maxi(3, floori(width / 2.15))
	for side in [-1.0, 1.0]:
		for cell in count:
			var x := (float(cell) + 0.5) * (width / count) - width * 0.5
			var center := origin + Vector3(x, level, side * (depth * 0.5 + 0.03)).rotated(Vector3.UP, angle)
			var glass := WINDOW_LIT if (cell + floor_number * 2) % 5 == 0 else WINDOW
			_box(center, Vector3(width / count * 0.62, 1.42, 0.08), glass, angle)
			_box(center - Vector3.UP * 0.62, Vector3(width / count * 0.72, 0.10, 0.18), DARK, angle)
		var strip := origin + Vector3(0, level + 1.03, side * (depth * 0.5 + 0.07)).rotated(Vector3.UP, angle)
		_box(strip, Vector3(width, 0.07, 0.16), CURB, angle)

func _bench(base: Vector3) -> void:
	_box(base + Vector3.UP * 0.46, Vector3(1.75, 0.13, 0.46), Color("#89604a"))
	_box(base + Vector3(0, 0.77, -0.19), Vector3(1.75, 0.29, 0.09), Color("#a87858"))
	for x in [-0.63, 0.63]:
		_box(base + Vector3(x, 0.22, 0), Vector3(0.13, 0.44, 0.38), DARK)

func _palm(base: Vector3) -> void:
	var trunk := CylinderMesh.new()
	trunk.rings = 0
	trunk.top_radius = 0.08
	trunk.bottom_radius = 0.17
	trunk.height = 4.4
	trunk.radial_segments = 7
	var plant := MeshInstance3D.new()
	plant.mesh = trunk
	plant.material_override = _material(Color("#9e7957"))
	plant.position = base + Vector3(0, 2.10, 0)
	plant.rotation.z = 0.12
	add_child(plant)
	var leaf := _palm_leaf()
	for i in 10:
		var angle := float(i) * TAU / 10.0
		var blade := MeshInstance3D.new()
		blade.mesh = leaf
		blade.material_override = _material(GRASS.darkened(float(i % 3) * 0.13))
		blade.position = base + Vector3(-0.26, 4.20, 0)
		blade.rotation = Vector3(-0.26 + float(i % 3) * 0.20, angle, 0)
		blade.scale = Vector3.ONE * (0.76 + float(i % 3) * 0.13)
		add_child(blade)

func _palm_leaf() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for section in 5:
		var t := float(section) / 5.0
		var next := float(section + 1) / 5.0
		var a := Vector3(0, 0.35 * sin(t * PI) - 0.71 * t * t, t * 2.6)
		var b := Vector3(0, 0.35 * sin(next * PI) - 0.71 * next * next, next * 2.6)
		var wing_a := Vector3(sin(t * PI) * 0.34, -0.065, 0.09)
		var wing_b := Vector3(sin(next * PI) * 0.34, -0.065, 0.09)
		for vertex: Vector3 in [a - wing_a, a, b - wing_b, a, b, b - wing_b,
			a, a + wing_a, b, a + wing_a, b + wing_b, b]:
			tool.add_vertex(vertex)
	tool.generate_normals()
	return tool.commit()

func _pier(point: Vector2) -> void:
	_box(Vector3(point.x, -0.14, point.y), Vector3(Map.PIER_SIZE.x, 0.28, Map.PIER_SIZE.y), Color("#8f7258"), 0.0, true)
	for i in 24:
		_box(Vector3(point.x, 0.010, point.y - 13.4 + float(i) * 1.16), Vector3(4.3, 0.018, 0.035), Color("#6d5b4a"))
	for side in [-1.0, 1.0]:
		for z in [-10.0, -5.0, 0.0, 5.0, 10.0, 13.5]:
			var x: float = point.x + side * 2.08
			_box(Vector3(x, -2.08, point.y + z), Vector3(0.23, 6.0, 0.23), DARK, 0.0, true)
			_box(Vector3(x, 0.96, point.y + z), Vector3(0.30, 0.13, 0.30), PAINT)
			if z == -10.0 or z == 0.0 or z == 10.0:
				_night_fixture(Vector3(x, 1.08, point.y + z), Vector3(.23, .14, .23))

func _waterfront_details() -> void:
	# Openings between the short rail sections lead to the beach and both piers.
	for x: float in [-60, -56.55, -40, -36.55, -25, -21.55, 6, 9.45, 17, 20.45, 45, 48.45, 57]:
		Landmark.place(self, FLOWER_RAIL, Vector3(x, ground_height(19.7), 19.7))
	for berth: Vector3 in [Vector3(42, 0.45, 56), Vector3(-64, -0.63, 65), Vector3(29, 1.16, 90)]:
		Landmark.place(self, SAILBOAT, Vector3(berth.x, WATER_LEVEL, berth.z), berth.y)
	for index in 7:
		_box(Vector3(-4.0 + index * 1.6, ground_height(21.5) + 0.015, 21.5),
			Vector3(0.62, 0.045, 1.08), PAINT)
	for x in [-17.0, 18.0, 54.0]:
		var buoy := SphereMesh.new()
		buoy.radial_segments = 20
		buoy.rings = 10
		buoy.radius = 0.34
		buoy.height = 0.68
		var node := MeshInstance3D.new()
		node.mesh = buoy
		node.material_override = _material(Color("#e18c52"))
		node.position = Vector3(x, WATER_LEVEL + 0.10, 42.5)
		add_child(node)
	for pos in [Vector3(-89, -1, 99), Vector3(75, -1, 117), Vector3(90, -1, 125)]:
		var rock := SphereMesh.new()
		rock.radial_segments = 9
		rock.rings = 5
		rock.radius = 1.0
		rock.height = 2.0
		var island := MeshInstance3D.new()
		island.mesh = rock
		island.material_override = _material(Color("#73918e"))
		island.position = pos
		island.scale = Vector3(12, 4.2, 7)
		add_child(island)

func _sky() -> void:
	var daylight := WorldEnvironment.new()
	_environment = Environment.new()
	var sky := Sky.new()
	var horizon := ShaderMaterial.new()
	horizon.shader = preload("res://assets/illustrated_clouds.gdshader")
	sky.sky_material = horizon
	_environment.background_mode = Environment.BG_SKY
	_environment.sky = sky
	_environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_environment.ambient_light_color = Color("#d3e8ed")
	_environment.ambient_light_energy = 0.56
	_environment.fog_enabled = true
	_environment.fog_light_color = Color("#a3bbb7")
	_environment.fog_density = 0.00022
	_environment.fog_sky_affect = 0.12
	daylight.environment = _environment
	add_child(daylight)
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-39, -51, 0)
	_sun.light_color = Color("#ffdfad")
	_sun.light_energy = 0.86
	_sun.shadow_enabled = true
	_sun.directional_shadow_max_distance = 160.0
	add_child(_sun)
	for i in PATH_LIGHT_COUNT:
		var light := OmniLight3D.new()
		light.name = "HarborPathLight%d" % i
		light.light_color = Color("ffd6a3")
		light.omni_range = 13.0
		light.omni_attenuation = 1.35
		light.shadow_enabled = false
		light.hide()
		add_child(light)
		_path_lights.append(light)
	_create_rain()

func _create_rain() -> void:
	_rain = GPUParticles3D.new()
	_rain.name = "EveningRain"
	_rain.amount = 420
	_rain.lifetime = 1.15
	_rain.emitting = false
	_rain.visibility_aabb = AABB(Vector3(-28, -16, -28), Vector3(56, 36, 56))
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(24, 7, 24)
	process.direction = Vector3(.12, -1.0, .04)
	process.spread = 7.0
	process.initial_velocity_min = 18.0
	process.initial_velocity_max = 22.0
	process.gravity = Vector3(0, -2.0, 0)
	_rain.process_material = process
	var drops := QuadMesh.new()
	drops.size = Vector2(.022, .68)
	var rain_material := StandardMaterial3D.new()
	rain_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rain_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rain_material.albedo_color = Color(.57, .77, .88, .55)
	rain_material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	drops.material = rain_material
	_rain.draw_pass_1 = drops
	add_child(_rain)

func _sign(caption: String, point: Vector3, points: int, tint: Color, angle := 0.0) -> void:
	var text := Label3D.new()
	text.text = caption
	text.font = preload("res://assets/ui_font.ttc")
	text.font_size = points
	text.outline_size = 4
	text.modulate = tint
	text.pixel_size = 0.009
	text.position = point
	text.rotation.y = angle
	add_child(text)

func _barrier(point: Vector3, dimension: Vector3, layer := 1) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	body.position = point
	var shape := BoxShape3D.new()
	shape.size = dimension
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	add_child(body)

func _box(point: Vector3, dimension: Vector3, tint: Color, angle := 0.0, solid := false) -> void:
	var pose := Transform3D(Basis(Vector3.UP, angle).scaled_local(dimension), point)
	if not _boxes.has(tint):
		_boxes[tint] = []
	_boxes[tint].append(pose)
	if solid:
		_barrier(point, dimension)

func _flush_boxes() -> void:
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE
	for tint: Color in _boxes:
		var poses: Array = _boxes[tint]
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = cube
		batch.instance_count = poses.size()
		for i in poses.size():
			batch.set_instance_transform(i, poses[i])
		var group := MultiMeshInstance3D.new()
		group.multimesh = batch
		group.material_override = _material(tint)
		add_child(group)
	_boxes.clear()

func _material(tint: Color) -> StandardMaterial3D:
	if not _materials.has(tint):
		var surface := StandardMaterial3D.new()
		surface.albedo_color = tint
		surface.roughness = 0.82
		if tint == WINDOW_LIT:
			surface.emission_enabled = true
			surface.emission = Color("ffe0bb")
			surface.emission_energy_multiplier = _night_factor * WINDOW_EMISSION
		elif tint == LANTERN_GLASS:
			surface.emission_enabled = true
			surface.emission = tint
			surface.emission_energy_multiplier = _night_factor * LANTERN_EMISSION
		_materials[tint] = surface
	return _materials[tint]
