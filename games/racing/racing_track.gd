extends Node3D

const Landmark := preload("res://scripts/landmark.gd")
const VILLAGE_CLIFF := preload("res://games/racing/assets/models/villages_cliff.glb")
const BEACON_HEADLAND := preload("res://games/racing/assets/models/beacon_headland.glb")

const START_GANTRY := preload("res://games/racing/assets/models/aurora_start_gantry.glb")
const HALF_WIDTH := 6.3
const BARRIER_MARGIN := 0.88
const POINTS := [
	Vector2(-34, 60), Vector2(25, 60), Vector2(67, 47), Vector2(85, 13),
	Vector2(74, -27), Vector2(49, -59), Vector2(9, -69), Vector2(-21, -52),
	Vector2(-54, -49), Vector2(-76, -27), Vector2(-77, 22), Vector2(-62, 48),
]
const SKYLINE := Color("#3f506d")
const PAINT := Color("#d8f5ee")
const MINT := Color("#68f2d8")
const CORAL := Color("#f8a293")
const DARK := Color("#222e48")

var length := 0.0
var _signal_lamps: Array[MeshInstance3D] = []
var _signal_off := _surface(Color("#263743"))
var _signal_red := _surface(Color("#ff4d3c"), 1.15)
var _signal_green := _surface(Color("#51ffae"), 1.1)
var _signal_phase := -1
var _line := Curve3D.new()
var _boxes: Dictionary[Color, Array] = {}

func prepare_route() -> void:
	name = "AuroraBay"
	_line.bake_interval = 0.55
	for i in POINTS.size() + 1:
		var index := i % POINTS.size()
		var point := _location(POINTS[index])
		var last := _location(POINTS[posmod(index - 1, POINTS.size())])
		var next := _location(POINTS[(index + 1) % POINTS.size()])
		var handle := (next - last) * 0.142
		_line.add_point(point, -handle, handle)
	length = _line.get_baked_length()
	var floor_body := StaticBody3D.new()
	floor_body.name = "StartingGridFloor"
	floor_body.position = center(-7.0) + Vector3.DOWN * 0.10
	var shape := BoxShape3D.new()
	shape.size = Vector3(19.0, 0.20, 19.0)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	floor_body.add_child(collision)
	add_child(floor_body)
	_build_sky()

func build_road() -> void:
	_ribbon(-HALF_WIDTH - 1.28, HALF_WIDTH + 1.28, -0.12, Color("#6b7e95"))
	_ribbon(-HALF_WIDTH, HALF_WIDTH, 0.006, Color("#354358"), true)
	for side: float in [-1.0, 1.0]:
		var edge := side * (HALF_WIDTH - 0.62)
		_ribbon(edge - 0.052, edge + 0.052, 0.019, PAINT)
	var marks := ceili(length / 2.85)
	for i in marks:
		var at := float(i) * length / marks
		var rotation := yaw_at(at)
		for side: float in [-1.0, 1.0]:
			_box(point(at, side * (HALF_WIDTH - 0.20), 0.055), Vector3(0.60, 0.11, 2.93),
				Color("#d75c59") if i % 2 == 0 else PAINT, rotation)
			_box(point(at, side * (HALF_WIDTH + 0.39), 0.26), Vector3(0.35, 0.62, 2.92), DARK, rotation)
			_box(point(at, side * (HALF_WIDTH + 0.39), 0.60), Vector3(0.28, 0.10, 2.94),
				MINT if i % 4 < 3 else CORAL, rotation)
		if i % 3 == 0 and at > 4.0 and at < length - 4.0:
			for lane: float in [-1.92, 1.92]:
				_box(point(at, lane, 0.035), Vector3(0.081, 0.009, 1.61), Color("#a7bfc8"), rotation)
	for row in 2:
		for cell in 12:
			var at := 0.45 + row * 0.67
			_box(point(at, (float(cell) - 5.5) * 0.89, 0.043), Vector3(0.86, 0.014, 0.64),
				PAINT if (row + cell) % 2 == 0 else DARK, yaw_at(at))
	_start_arch()

func decorate() -> void:
	var ocean := PlaneMesh.new()
	ocean.size = Vector2(620.0, 620.0)
	var sea := MeshInstance3D.new()
	sea.mesh = ocean
	sea.position.y = -0.37
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var water := ShaderMaterial.new()
	water.shader = preload("res://games/racing/racing_water.gdshader")
	sea.material_override = water
	add_child(sea)
	var island := CylinderMesh.new()
	island.rings = 0
	island.top_radius = 1.0
	island.bottom_radius = 1.02
	island.height = 0.20
	island.radial_segments = 28
	for field: Vector3 in [Vector3(0, -0.24, -4), Vector3(-36, -0.26, 34), Vector3(31, -0.28, 15)]:
		var terrain := MeshInstance3D.new()
		terrain.mesh = island
		terrain.scale = Vector3(63.0 if is_zero_approx(field.x) else 23.0, 1.0, 50.0 if is_zero_approx(field.x) else 18.0)
		terrain.position = field
		terrain.material_override = _surface(Color("#3b626f"))
		add_child(terrain)
	for i in 22:
		var at := float(i) * length / 22.0 + 16.0
		for side: float in [-1.0, 1.0]:
			_lamp(at, side * (HALF_WIDTH + 0.85))
		if i % 2 == 0:
			_bank_sign(at + 3.0, signf(curvature(at + 9.0)))
	# Place the beacon just outside the first bend so drivers can sight it from the grid.
	Landmark.place(self, BEACON_HEADLAND, Vector3(83, -1.1, 72), 1.93, 1.42)
	Landmark.place(self, VILLAGE_CLIFF, Vector3(-94, -2.0, -55), -1.19, 1.72)
	for bluff: Vector3 in [Vector3(39, 0.36, 28), Vector3(24, -2.2, 20), Vector3(6, 0.91, 11),
			Vector3(-19, 2.73, -8), Vector3(-38, 1.08, -16), Vector3(-51, -0.71, 0)]:
		Landmark.place(self, VILLAGE_CLIFF, Vector3(bluff.x, -1.3, bluff.z), bluff.y, 1.0)
	_grandstand(28.0)
	_grandstand(length - 25.0)
	_flush()

func center(at: float) -> Vector3:
	return _line.sample_baked(fposmod(at, length), true)

func forward(at: float) -> Vector3:
	return (center(at + 0.72) - center(at - 0.72)).normalized()

func yaw_at(at: float) -> float:
	var direction := forward(at)
	return atan2(-direction.x, -direction.z)

func curvature(at: float) -> float:
	return -forward(at - 2.8).signed_angle_to(forward(at + 2.8), Vector3.UP) / 5.6

func point(at: float, lateral: float, height := 0.0) -> Vector3:
	return center(at) + forward(at).cross(Vector3.UP) * lateral + Vector3.UP * height

func map_outline() -> PackedVector2Array:
	var contour := PackedVector2Array()
	for i in 75:
		var position := center(float(i) * length / 75.0)
		contour.append(Vector2(position.x, position.z))
	contour.append(contour[0])
	return contour

func _ribbon(left: float, right: float, height: float, tint: Color, asphalt := false) -> void:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var intervals := ceili(length / 1.70)
	for i in intervals:
		var at := float(i) * length / intervals
		var next := float(i + 1) * length / intervals
		var a := point(at, left, height)
		var b := point(at, right, height)
		var c := point(next, left, height)
		var d := point(next, right, height)
		var corners := [a, b, c, d]
		var paint_uv := [Vector2(left, at), Vector2(right, at), Vector2(left, next), Vector2(right, next)]
		for index: int in [0, 2, 1, 1, 2, 3]:
			if asphalt:
				mesh.set_uv(paint_uv[index])
			mesh.add_vertex(corners[index])
	mesh.generate_normals()
	var shape := MeshInstance3D.new()
	shape.mesh = mesh.commit()
	if asphalt:
		var asphalt_paint := ShaderMaterial.new()
		asphalt_paint.shader = preload("res://games/racing/worn_asphalt.gdshader")
		shape.material_override = asphalt_paint
	else:
		shape.material_override = _surface(tint)
	add_child(shape)

func _start_arch() -> void:
	const AT := 2.30
	var arch := Landmark.place(self, START_GANTRY, center(AT), yaw_at(AT))
	arch.name = "StartGantry"
	var nameplate := Label3D.new()
	nameplate.text = "极光环湾"
	nameplate.font = preload("res://assets/ui_font.ttc")
	nameplate.font_size = 86
	nameplate.outline_size = 0
	nameplate.pixel_size = 0.0066
	nameplate.modulate = PAINT
	nameplate.position = Vector3(0, 5.61, 0.59)
	arch.add_child(nameplate)
	var lens := SphereMesh.new()
	lens.radius = 0.210
	lens.height = 0.42
	lens.radial_segments = 24
	lens.rings = 6
	for x: float in [-0.79, 0.0, 0.79]:
		var lamp := MeshInstance3D.new()
		lamp.mesh = lens
		lamp.position = Vector3(x, 4.67, 0.506)
		lamp.scale.z = 0.32
		lamp.material_override = _signal_off
		arch.add_child(lamp)
		_signal_lamps.append(lamp)

func show_start_signal(seconds: int) -> void:
	if _signal_phase == seconds:
		return
	_signal_phase = seconds
	for i in _signal_lamps.size():
		var paint := _signal_off
		if seconds == 0:
			paint = _signal_green
		elif seconds > 0 and i < 4 - seconds:
			paint = _signal_red
		_signal_lamps[i].material_override = paint

func _bank_sign(at: float, bend: float) -> void:
	if is_zero_approx(bend):
		return
	var side := -bend
	var angle := yaw_at(at)
	var post := side * (HALF_WIDTH + 0.96)
	_box(point(at, post, 0.82), Vector3(0.13, 1.63, 0.18), DARK, angle)
	_box(point(at, post, 1.53), Vector3(1.48, 0.59, 0.18), DARK, angle)
	for i in 2:
		var offset := post + (i - 0.5) * 0.54
		_box(point(at - 0.105, offset, 1.64), Vector3(0.085, 0.30, 0.09), CORAL, angle, bend * 0.71)
		_box(point(at - 0.105, offset, 1.43), Vector3(0.085, 0.30, 0.09), CORAL, angle, -bend * 0.71)

func _lamp(at: float, lateral: float) -> void:
	var angle := yaw_at(at)
	_box(point(at, lateral, 1.72), Vector3(0.072, 3.44, 0.077), SKYLINE, angle)
	_box(point(at, lateral - signf(lateral) * 0.43, 3.38), Vector3(0.89, 0.095, 0.14), DARK, angle)
	_box(point(at, lateral - signf(lateral) * 0.72, 3.32), Vector3(0.32, 0.08, 0.24), PAINT, angle)

func _grandstand(at: float) -> void:
	var angle := yaw_at(at)
	for row in 6:
		var lateral := -9.4 - row * 1.10
		_box(point(at, lateral, 0.29 + row * 0.36), Vector3(1.16, 0.57, 17.0), Color("#687189"), angle)
		for place in range(-7, 8):
			var anchor := point(at, lateral, 0.62 + row * 0.36) + forward(at) * place
			_box(anchor, Vector3(0.51, 0.20, 0.55), MINT.darkened(0.42) if row % 2 == 0 else CORAL.darkened(0.38), angle)
	var roof := point(at, -15.3, 4.32)
	_box(roof, Vector3(6.42, 0.20, 17.8), SKYLINE, angle)
	for side in [-1, 1]:
		_box(roof + forward(at) * (side * 7.8) + Vector3.DOWN * 1.07, Vector3(0.21, 3.34, 0.22), DARK, angle)

func _build_sky() -> void:
	var environment := WorldEnvironment.new()
	var look := Environment.new()
	var sky := Sky.new()
	var horizon := ShaderMaterial.new()
	horizon.shader = preload("res://games/racing/racing_sky.gdshader")
	sky.sky_material = horizon
	look.sky = sky
	look.background_mode = Environment.BG_SKY
	look.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	look.ambient_light_color = Color("#b4cae4")
	look.ambient_light_energy = 0.68
	look.fog_enabled = true
	look.fog_light_color = Color("#9ca8c1")
	look.fog_density = 0.0038
	look.fog_sky_affect = 0.10
	environment.environment = look
	add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-33, 125, 0)
	sun.light_color = Color("#ffdcb9")
	sun.light_energy = 0.87
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 72.0
	add_child(sun)

func _location(point_2d: Vector2) -> Vector3:
	return Vector3(point_2d.x, 0, point_2d.y)

func _box(position_3d: Vector3, dimensions: Vector3, tint: Color, angle := 0.0, roll := 0.0) -> void:
	if not _boxes.has(tint):
		_boxes[tint] = []
	var basis := Basis.from_euler(Vector3(0, angle, roll))
	_boxes[tint].append(Transform3D(basis.scaled_local(dimensions), position_3d))

func _flush() -> void:
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE
	for tint: Color in _boxes:
		var placements: Array = _boxes[tint]
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = cube
		batch.instance_count = placements.size()
		for i in placements.size():
			batch.set_instance_transform(i, placements[i])
		var group := MultiMeshInstance3D.new()
		group.multimesh = batch
		group.material_override = _surface(tint, 0.28 if tint == MINT or tint == CORAL else 0.0)
		add_child(group)
	_boxes.clear()

func _surface(tint: Color, glow := 0.0) -> StandardMaterial3D:
	var surface := StandardMaterial3D.new()
	surface.albedo_color = tint
	surface.roughness = 0.75
	if glow > 0.0:
		surface.emission_enabled = true
		surface.emission = tint
		surface.emission_energy_multiplier = glow
	return surface
