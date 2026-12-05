extends Node3D

const Landmark := preload("res://scripts/landmark.gd")
const CURVED_LAMP := preload("res://games/harbor/assets/models/promenade_lamp.glb")
const FLOWER_RAIL := preload("res://games/harbor/assets/models/flower_balustrade.glb")
const SAILBOAT := preload("res://games/harbor/assets/models/lateen_boat.glb")

const WEST := -74.0
const EAST := 74.0
const NORTH := -66.0
const SOUTH := 68.0
const WATER_LEVEL := -1.10
const DRIVING_LIMIT := 1 << 4
const SPAWN := Vector3(-11.0, 0.06, 3.2)
const CAR_SPOTS := [Vector3(-3.6, 0.04, 4.8), Vector3(4.0, 0.04, -35.0)]
const RIVAL_SPOTS := [Vector3(-20.0, 0.05, 1.0), Vector3(-25.0, 0.05, -4.8)]
const PROFILE := [Vector2(-71, 0), Vector2(19, 0), Vector2(24, -0.46),
	Vector2(28, -1.40), Vector2(34, -3.38), Vector2(43, -5.25), Vector2(72, -5.25)]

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

var _materials: Dictionary[Color, StandardMaterial3D] = {}
var _boxes: Dictionary[Color, Array] = {}

var buildings: Array[Rect2] = []

func prepare_ground() -> void:
	name = "HarborWaterfront"
	_sky()
	var floor_body := StaticBody3D.new()
	floor_body.name = "StreetAndSeabed"
	add_child(floor_body)
	for i in PROFILE.size() - 1:
		var start: Vector2 = PROFILE[i]
		var finish: Vector2 = PROFILE[i + 1]
		var west_front := Vector3(WEST - 4.0, start.y, start.x)
		var east_front := Vector3(EAST + 4.0, start.y, start.x)
		var west_back := Vector3(WEST - 4.0, finish.y, finish.x)
		var east_back := Vector3(EAST + 4.0, finish.y, finish.x)
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		for vertex: Vector3 in [west_front, east_front, west_back, east_front, east_back, west_back]:
			surface.add_vertex(vertex)
		surface.generate_normals()
		var mesh := surface.commit()
		var slab := MeshInstance3D.new()
		slab.mesh = mesh
		slab.material_override = _material(CONCRETE if i == 0 else SAND.darkened(float(i - 1) * 0.08))
		add_child(slab)
		var collision := CollisionShape3D.new()
		collision.shape = mesh.create_trimesh_shape()
		floor_body.add_child(collision)
	var ocean := PlaneMesh.new()
	ocean.size = Vector2(500, 232)
	var water := MeshInstance3D.new()
	water.name = "HarborWater"
	water.mesh = ocean
	water.position = Vector3(0, WATER_LEVEL, 139)
	var sheen := ShaderMaterial.new()
	sheen.shader = preload("res://games/harbor/harbor_water.gdshader")
	water.material_override = sheen
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)
	_barrier(Vector3(WEST - 0.5, 1, 0), Vector3(1, 20, 144))
	_barrier(Vector3(EAST + 0.5, 1, 0), Vector3(1, 20, 144))
	_barrier(Vector3(0, 1, NORTH - 0.5), Vector3(150, 20, 1))
	_barrier(Vector3(0, 1, SOUTH + 0.5), Vector3(150, 20, 1))
	_barrier(Vector3(0, -0.25, 24.0), Vector3(150, 2, 0.6), DRIVING_LIMIT)

static func ground_height(z: float) -> float:
	for i in PROFILE.size() - 1:
		var start: Vector2 = PROFILE[i]
		var finish: Vector2 = PROFILE[i + 1]
		if z <= finish.x:
			return lerpf(start.y, finish.y, clampf(inverse_lerp(start.x, finish.x, z), 0.0, 1.0))
	return PROFILE.back().y

func build_districts() -> void:
	_streets()
	_plaza()
	_building(Vector2(-19, -38), Vector3(16, 16, 19), Color("#b38368"), 5)
	_building(Vector2(-37, -47), Vector3(15, 11, 12), Color("#e5ba88"), 3)
	_building(Vector2(-58, -21), Vector3(17, 13, 18), Color("#ad8f89"), 4)
	_building(Vector2(-61, -46), Vector3(13, 20, 17), Color("#b49a80"), 6)
	_building(Vector2(18, -38), Vector3(16, 19, 20), Color("#97a7a0"), 6)
	_building(Vector2(36, -44), Vector3(12, 25, 13), Color("#a9968d"), 8)
	_building(Vector2(63, -43), Vector3(15, 16, 18), Color("#8b9e9a"), 5)
	_building(Vector2(59, -9), Vector3(19, 10, 11), Color("#d3ae7f"), 3)
	_building(Vector2(25, -3), Vector3(20, 8, 12), Color("#d2b09b"), 2)
	_building(Vector2(-42, -3), Vector3(12, 8, 13), Color("#e1bb93"), 2)
	_sign("夜航咖啡", Vector3(24, 3.3, 3.09), 43, Color("#f5d6a1"))
	_sign("港湾车库", Vector3(-42, 3.3, 3.59), 44, Color("#d5efe0"))
	_sign("潮汐港", Vector3(14.4, 3.3, 19.05), 49, Color("#fbdf9d"))
	_sign("潮汐港", Vector3(14.4, 3.3, 18.85), 49, Color("#fbdf9d"), PI)
	_box(Vector3(14.4, 3.3, 18.95), Vector3(4.65, 0.87, 0.16), TEAL)
	for x in [12.3, 16.5]:
		_box(Vector3(x, 1.67, 18.95), Vector3(0.11, 3.32, 0.11), DARK, 0.0, true)
	for z in [-53.0, -39.0, -24.0, 4.0]:
		for x in [-8.0, 8.0]:
			_lamp(Vector3(x, 0, z))
	for x in [-59.0, -44.0, -29.0, -14.0, 13.0, 28.0, 43.0, 58.0]:
		Landmark.place(self, CURVED_LAMP, Vector3(x, 0, 16.9))
		_palm(Vector3(x + 3.5, 0, 18.1))
	_bench(Vector3(-16, 0, 5.5))
	_bench(Vector3(-27, 0, 5.5))
	_bench(Vector3(12, 0, 17.8))
	_bench(Vector3(21, 0, 17.8))
	_pier(Vector2(33.0, 32.0))
	_pier(Vector2(-49.0, 31.5))
	_waterfront_details()
	_flush_boxes()

func _streets() -> void:
	for x in [-51.0, 0.0, 47.0]:
		var width := 12.0 if is_zero_approx(x) else 9.0
		_box(Vector3(x, 0.008, -26), Vector3(width, 0.016, 80), ASPHALT)
		for z in range(-64, 16, 5):
			if (-31 <= z and z <= -17) or (7 <= z and z <= 17):
				continue
			_box(Vector3(x, 0.026, float(z)), Vector3(0.14, 0.015, 2.3), OCHRE)
		for side in [-1.0, 1.0]:
			_box(Vector3(x + side * (width * 0.5 + 0.26), 0.046, -48), Vector3(0.5, 0.09, 30), CURB)
			_box(Vector3(x + side * (width * 0.5 + 0.26), 0.046, -7.5), Vector3(0.5, 0.09, 26), CURB)
	for z in [-24.0, 11.0]:
		_box(Vector3(0, 0.011, z), Vector3(148, 0.021, 11), ASPHALT)
		for x in range(-71, 74, 5):
			if absf(float(x)) < 9.0 or absf(float(x) - 47.0) < 8.0 or absf(float(x) + 51.0) < 8.0:
				continue
			_box(Vector3(float(x), 0.029, z), Vector3(2.5, 0.016, 0.14), OCHRE)
		for sx in [-51.0, 0.0, 47.0]:
			for i in range(-4, 5):
				for edge in [-1.0, 1.0]:
					_box(Vector3(sx + i * 0.86, 0.032, z + edge * 4.4), Vector3(0.44, 0.016, 1.22), PAINT)
	_box(Vector3(0, 0.035, 17.45), Vector3(148, 0.070, 3.75), Color("#ceb8a3"))
	_box(Vector3(0, 0.079, 16.24), Vector3(148, 0.025, 0.12), OCHRE)
	_box(Vector3(0, 0.079, 18.78), Vector3(148, 0.025, 0.12), CURB)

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

func _building(point: Vector2, dimension: Vector3, tint: Color, floors: int) -> void:
	var footprint := Vector2(dimension.x, dimension.z)
	buildings.append(Rect2(point - footprint * 0.5, footprint))
	var height := dimension.y
	var origin := Vector3(point.x, 0, point.y)
	_box(origin + Vector3.UP * height * 0.5, dimension, tint, 0.0, true)
	_box(origin + Vector3.UP * (height + 0.05), Vector3(dimension.x + 0.46, 0.25, dimension.z + 0.46), tint.lightened(0.18))
	_box(origin + Vector3.UP * (height + 0.34), Vector3(dimension.x * 0.86, 0.25, dimension.z * 0.86), DARK)
	_box(origin + Vector3(dimension.x * 0.19, height + 0.70, -dimension.z * 0.18), Vector3(2.95, 1.1, 2.04), tint.darkened(0.16))
	_box(origin + Vector3(dimension.x * 0.22, height + 1.64, -dimension.z * 0.18), Vector3(0.09, 1.8, 0.09), DARK)
	for floor_number in floors:
		var level := (floor_number + 0.66) * (height / floors)
		_facade(origin, dimension.x, dimension.z, level, 0.0, floor_number)
		_facade(origin, dimension.z, dimension.x, level, PI * 0.5, floor_number)
	_box(origin + Vector3(0, 1.12, dimension.z * 0.5 + 0.034), Vector3(2.4, 2.23, 0.09), DARK)
	_box(origin + Vector3(0, 2.49, dimension.z * 0.5 + 0.71), Vector3(3.65, 0.17, 1.48), TEAL)
	for side in [-1.0, 1.0]:
		_box(origin + Vector3(side * (dimension.x * 0.5 - 0.35), 0.20, dimension.z * 0.5 + 0.46),
			Vector3(0.64, 0.40, 0.85), DARK)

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

func _lamp(base: Vector3) -> void:
	_box(base + Vector3.UP * 1.92, Vector3(0.075, 3.84, 0.075), DARK)
	_box(base + Vector3.UP * 0.13, Vector3(0.22, 0.26, 0.22), DARK)
	_box(base + Vector3(0, 3.72, -0.32), Vector3(0.075, 0.085, 0.75), DARK)
	_box(base + Vector3(0, 3.68, -0.75), Vector3(0.31, 0.095, 0.40), PAINT)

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
	_box(Vector3(point.x, -0.14, point.y), Vector3(4.3, 0.28, 28), Color("#8f7258"), 0.0, true)
	for i in 24:
		_box(Vector3(point.x, 0.010, point.y - 13.4 + float(i) * 1.16), Vector3(4.3, 0.018, 0.035), Color("#6d5b4a"))
	for side in [-1.0, 1.0]:
		for z in [-10.0, -5.0, 0.0, 5.0, 10.0, 13.5]:
			var x: float = point.x + side * 2.08
			_box(Vector3(x, -2.08, point.y + z), Vector3(0.23, 6.0, 0.23), DARK, 0.0, true)
			_box(Vector3(x, 0.96, point.y + z), Vector3(0.30, 0.13, 0.30), PAINT)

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
	var scenery := Environment.new()
	var sky := Sky.new()
	var horizon := ShaderMaterial.new()
	horizon.shader = preload("res://assets/illustrated_clouds.gdshader")
	sky.sky_material = horizon
	scenery.background_mode = Environment.BG_SKY
	scenery.sky = sky
	scenery.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	scenery.ambient_light_color = Color("#d3e8ed")
	scenery.ambient_light_energy = 0.56
	scenery.fog_enabled = true
	scenery.fog_light_color = Color("#a3bbb7")
	scenery.fog_density = 0.0026
	scenery.fog_sky_affect = 0.12
	daylight.environment = scenery
	add_child(daylight)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-39, -51, 0)
	sun.light_color = Color("#ffdfad")
	sun.light_energy = 0.86
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 86.0
	add_child(sun)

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
		_materials[tint] = surface
	return _materials[tint]
