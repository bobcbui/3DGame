extends RefCounted
## A common water surface receives the river and lake and extends to the offshore islands.

const Journey := preload("res://games/cultivation/cultivation_journey_data.gd")
const NativeMesh := preload("res://games/cultivation/cultivation_native_mesh.gd")
const Yunling := preload("res://games/cultivation/cultivation_yunling.gd")
const WATER := preload("res://games/cultivation/assets/island_water.gdshader")
const GRID := 40
const STEP := 2.8
const HORIZON := 760.0
const ISLANDS := [Vector4(184, 22, 24, 14), Vector4(225, -138, 24, 16), Vector4(58, -397, 33, 22),
	Vector4(-220, -248, 26, 17), Vector4(-166, -22, 30, 19), Vector4(-155, 131, 21, 13),
	Vector4(-33, 162, 30, 21), Vector4(131, 139, 28, 18), Vector4(220, 74, 22, 11)]
const CORNERS := [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]

static var _water_mesh: ArrayMesh
static var _island_mesh: ArrayMesh
static var _wake_ring: TorusMesh

static func build_water(parent: Node3D, ground_height: Callable) -> void:
	if _water_mesh == null:
		_water_mesh = NativeMesh.island_grid(GRID, STEP, HORIZON)
		if _water_mesh == null:
			_water_mesh = _build_water_mesh(ground_height)
	var material := ShaderMaterial.new()
	material.shader = WATER
	material.set_shader_parameter("horizon_paint", preload("res://games/cultivation/assets/yunling_horizon.png"))
	material.set_shader_parameter("northern_survey", Yunling.survey_texture())
	material.set_shader_parameter("survey_origin", Yunling.ORIGIN - Vector2.ONE)
	material.set_shader_parameter("survey_span", Yunling.SPAN + Vector2.ONE * Yunling.GRID)
	_add_mesh(parent, "IslandWater", _water_mesh, material)

static func build_horizon(parent: Node3D) -> void:
	if _island_mesh == null:
		_island_mesh = NativeMesh.offshore(PackedVector4Array(ISLANDS))
		if _island_mesh == null:
			_island_mesh = _build_islands()
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://games/cultivation/assets/offshore_ridge.gdshader")
	surface.set_shader_parameter("strata", preload("res://games/cultivation/assets/yunling_limestone.webp"))
	_add_mesh(parent, "OffshoreIslands", _island_mesh, surface)

static func pulse(parent: Node3D, point: Vector3, facing: Vector3, swimming: bool) -> void:
	if _wake_ring == null:
		_wake_ring = TorusMesh.new()
		_wake_ring.inner_radius = 0.215
		_wake_ring.outer_radius = 0.25
		_wake_ring.rings = 30
		_wake_ring.ring_segments = 5
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.70, 0.94, 0.90, 0.60 if swimming else 0.53)
	var ring := _add_mesh(parent, "SwimWake" if swimming else "WaterStep", _wake_ring, material)
	ring.position = Vector3(point.x, Journey.water_level(Vector2(point.x, point.z)) + 0.017, point.z) - facing * (0.22 if swimming else 0.05)
	ring.rotation.y = atan2(facing.x, facing.z)
	var tween := ring.create_tween().set_parallel()
	tween.tween_property(ring, "scale", Vector3(2.6, 0.76, 4.1) if swimming else Vector3(1.9, 0.65, 1.9), 0.52)
	tween.tween_property(material, "albedo_color:a", 0.0, 0.52)
	tween.chain().tween_callback(ring.queue_free)

static func _build_water_mesh(height_at: Callable) -> ArrayMesh:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z in range(-GRID, GRID):
		for x in range(-GRID, GRID):
			var origin := Vector2(x, z) * STEP
			for corner: Vector2 in CORNERS:
				var point := origin + corner * STEP
				var depth := maxf(0.0, Journey.WATER_Y - float(height_at.call(point.x, point.y)))
				var sea := smoothstep(-3.0, 5.0, Journey.coast_distance(point))
				_water_vertex(mesh, point, Color(minf(1.0, depth / 2.7), sea, 0.0))
	var edge := GRID * STEP
	for rect: Rect2 in [Rect2(-HORIZON, -HORIZON, HORIZON * 2, HORIZON - edge),
		Rect2(-HORIZON, edge, HORIZON * 2, HORIZON - edge),
		Rect2(-HORIZON, -edge, HORIZON - edge, edge * 2),
		Rect2(edge, -edge, HORIZON - edge, edge * 2)]:
		for corner: Vector2 in CORNERS:
			_water_vertex(mesh, rect.position + rect.size * corner, Color(1.0, 1.0, 0.0))
	return mesh.commit()

static func _water_vertex(mesh: SurfaceTool, point: Vector2, color: Color) -> void:
	mesh.set_normal(Vector3.UP)
	mesh.set_color(color)
	mesh.add_vertex(Vector3(point.x, Journey.WATER_Y, point.y))

static func _build_islands() -> ArrayMesh:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	for island: Vector4 in ISLANDS:
		for ring in 9:
			for sector in 48:
				for corner: Vector2 in CORNERS:
					var angle := TAU * (sector + corner.x) / 48.0
					var t := (ring + corner.y) / 9.0
					var stretch := 1.0 + 0.13 * sin(angle * 3.0 + island.x) + 0.09 * cos(angle * 5.0 - island.y)
					var disk := Vector2.from_angle(angle) * (island.z * stretch * t)
					var ridge := 0.74 + disk.x / island.z * 0.29 + sin(angle * 3.0 + island.y) * 0.29 * t
					ridge += 0.18 * cos(disk.x * 0.32 + disk.y * 0.09 + island.x)
					var height := pow(1.0 - t * t, 1.64) * island.w * ridge - 0.68
					var forest := Color("397775").lerp(Color("577f77"), smoothstep(0.0, 18.0, height))
					mesh.set_color(Color("8d9b83").lerp(forest, smoothstep(-0.1, 2.3, height)))
					mesh.add_vertex(Vector3(island.x + disk.x, Journey.WATER_Y + height, island.y + disk.y))
	mesh.generate_normals()
	return mesh.commit()

static func _add_mesh(parent: Node3D, label: String, mesh: Mesh, material: Material) -> MeshInstance3D:
	var view := MeshInstance3D.new()
	view.name = label
	view.mesh = mesh
	view.material_override = material
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(view, true)
	return view
