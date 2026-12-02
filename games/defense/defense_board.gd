extends Node3D

const START := Vector3(-0.5, 0.15, 6.1)
const PATH := [
	Vector2(-18, -15), Vector2(-18, -8), Vector2(-10, -8), Vector2(-10, -1),
	Vector2(2, -1), Vector2(2, -11), Vector2(13, -11), Vector2(13, 5),
	Vector2(7, 5), Vector2(7, 12), Vector2(-1, 12), Vector2(-1, 17),
]
const PADS := [
	Vector2(-15.0, -12.0), Vector2(-15.0, -5.0), Vector2(-12.3, -10.7), Vector2(-13, -2.7),
	Vector2(-7.4, -3.7), Vector2(-5.0, 2.25), Vector2(-0.8, -4.8), Vector2(4.8, -7.2),
	Vector2(7.4, -8.2), Vector2(10.8, -13.8), Vector2(15.8, -5.0), Vector2(10.1, 1.2),
	Vector2(10.0, 8.15), Vector2(4, 8.6), Vector2(2.5, 14.7), Vector2(-4, 14.5),
]
const RELAY_LABELS := ["前哨", "中继", "核心"]
const RELAY_STEPS := [7, 9, 11]
const ORCHARD := Color("#6e8e7d")
const WALK := Color("#b69a7d")
const TRIM := Color("#cfa771")
const ROCK := Color("#45545d")
const JADE := Color("#6ee5ca")
const AMBER := Color("#ffb878")
const CAP := Color("#576079")

var lengths := PackedFloat32Array()
var relay_distances := PackedFloat32Array()
var pads: Array[MeshInstance3D] = []
var relays: Array[MeshInstance3D] = []
var _pad_idle: StandardMaterial3D
var _pad_selected: StandardMaterial3D
var _beacon: StandardMaterial3D
var _standby: StandardMaterial3D
var _offline: StandardMaterial3D
var _solid: Dictionary[Color, Array] = {}
var _bubble: SphereMesh
var _ray: CylinderMesh

func prepare() -> void:
	name = "StarlampFort"
	_sky()
	lengths.append(0.0)
	for i in range(1, PATH.size()):
		lengths.append(lengths[-1] + PATH[i - 1].distance_to(PATH[i]))
	for step in RELAY_STEPS:
		relay_distances.append(lengths[step])
	_collider(Vector3(0, -0.19, 0), Vector3(52, 0.38, 48))
	for side: float in [-1.0, 1.0]:
		_collider(Vector3(side * 23.8, 1, 0), Vector3(0.3, 5, 47))
		_collider(Vector3(0, 1, side * 21.0), Vector3(48, 5, 0.3))
	_box(Vector3(0, -0.22, 0), Vector3(54, 0.42, 49), ORCHARD)
	_box(Vector3(0, -1.17, 0), Vector3(53.7, 1.56, 48.75), Color("#536873"))
	_pad_idle = material(Color("#589e97"), 0.24)
	_pad_selected = material(Color("#d3fff0"), 0.58)
	_beacon = material(Color("#85f6ca"), 0.79)
	_standby = material(Color("#70a8bd"), 0.30)
	_offline = material(Color("#4e5865"), 0.0)
	_bubble = SphereMesh.new()
	_bubble.radial_segments = 10
	_bubble.rings = 5
	_ray = CylinderMesh.new()
	_ray.top_radius = 0.048
	_ray.bottom_radius = 0.072
	_ray.height = 1.0
	_ray.radial_segments = 8

func build_route() -> void:
	for i in range(1, PATH.size()):
		var start: Vector2 = PATH[i - 1]
		var finish: Vector2 = PATH[i]
		var direction := (finish - start).normalized()
		var yaw := atan2(-direction.x, -direction.y)
		var center := at((start + finish) * 0.5)
		var span := start.distance_to(finish)
		_box(center + Vector3.UP * 0.008, Vector3(3.48, 0.025, span + 3.48), Color("#a88777"), yaw)
		_box(center + Vector3.UP * (0.022 + i * 0.0008), Vector3(3.10, 0.023, span + 3.1), WALK, yaw)
		for edge: float in [-1.0, 1.0]:
			var offset := Vector3(edge * 1.45, 0.041, 0).rotated(Vector3.UP, yaw)
			_box(center + offset, Vector3(0.081, 0.012, span), TRIM, yaw)
		for slot in floori(span / 2.35):
			var anchor := at(start + direction * (float(slot) + 0.61) * 2.35, 0.047)
			_box(anchor + Vector3(0, -0.006, 0.93).rotated(Vector3.UP, yaw), Vector3(2.91, 0.007, 0.017), Color("#a58474"), yaw)
			_box(anchor + Vector3(-0.18, 0.0, 0).rotated(Vector3.UP, yaw), Vector3(0.29, 0.012, 0.12), TRIM, yaw + 0.61)
			_box(anchor + Vector3(0.18, 0.0, 0).rotated(Vector3.UP, yaw), Vector3(0.29, 0.012, 0.12), TRIM, yaw - 0.61)
	_gate()
	for i in PADS.size():
		var base := at(PADS[i])
		_box(base + Vector3.UP * 0.05, Vector3(2.21, 0.13, 2.21), ROCK)
		_box(base + Vector3.UP * 0.13, Vector3(1.82, 0.045, 1.82), CAP, PI * 0.25)
		var marker := _ring(base + Vector3.UP * 0.173, 0.61, 0.74, _pad_idle)
		pads.append(marker)
		var sign := title_3d(str(i + 1), base + Vector3.UP * 0.45, Color("#c7f1df"), 26)
		sign.pixel_size = 0.0065
	for i in relay_distances.size():
		var anchor := sample(relay_distances[i])
		var center := anchor + Vector3.UP * 0.95
		var basis := _octagon(1.06, 0.39)
		_part(basis, anchor + Vector3.UP * 0.19, material(ROCK))
		_part(_octagon(0.79, 0.36), anchor + Vector3.UP * 0.39, material(CAP))
		_ring(anchor + Vector3.UP * 0.55, 0.65, 0.82, _standby)
		var lantern := PrismMesh.new()
		lantern.size = Vector3(0.8, 1.1, 0.8)
		var core := _part(lantern, center + Vector3.UP * 0.14, _standby)
		core.rotation.y = PI * 0.25
		relays.append(core)
		title_3d(RELAY_LABELS[i], center + Vector3.UP * 1.35, Color("#fff2c5"), 40)

func decorate() -> void:
	for i in 11:
		var x := -23.6 + i * 4.7
		for z in [-21.2, 20.8]:
			_box(Vector3(x, 0.55, z), Vector3(4.59, 1.18, 0.65), ROCK)
			_box(Vector3(x, 1.15, z), Vector3(4.58, 0.15, 0.88), CAP)
			if i % 2 == 0:
				_lantern(Vector3(x, 0, z))
	for side: float in [-1.0, 1.0]:
		_box(Vector3(side * 23.3, 0.56, 0), Vector3(0.71, 1.2, 42.2), ROCK)
		_box(Vector3(side * 23.3, 1.18, 0), Vector3(0.92, 0.16, 42.1), CAP)
		for index in 5:
			_lantern(Vector3(side * 23.25, 0, -16.0 + index * 8.0))
	for site: Vector2 in [Vector2(-20, 5), Vector2(-12.2, 10), Vector2(-7.1, 16.8),
		Vector2(6.2, 17.2), Vector2(16.2, 11), Vector2(20.1, 2), Vector2(20, -13),
		Vector2(1.4, -16.8), Vector2(-8.5, -15.5), Vector2(-9.6, 6.1), Vector2(19, 16.2)]:
		_tree(at(site))
	for site: Vector2 in [Vector2(-16, 13.9), Vector2(-18, 11.3), Vector2(16.0, -16.1), Vector2(19.9, -16.7)]:
		var center := at(site)
		_box(center + Vector3(0, 0.45, 0), Vector3(1.25, 0.9, 1.25), ROCK, PI * 0.25)
		var diamond := _part(_octagon(0.57, 1.09), center + Vector3(0, 1.22, 0), material(JADE, 0.19))
		diamond.rotation.z = 0.28
	_foothills()
	_flush()

func select(index: int) -> void:
	for i in pads.size():
		pads[i].material_override = _pad_selected if i == index else _pad_idle

func show_relays(active: int, health: Array[int]) -> void:
	for i in relays.size():
		relays[i].material_override = _offline if health[i] <= 0 else (_beacon if active == i else _standby)
		relays[i].scale.y = 0.42 if health[i] <= 0 else 1.0

func sample(distance: float) -> Vector3:
	for i in range(1, lengths.size()):
		if distance <= lengths[i]:
			var ratio := clampf(inverse_lerp(lengths[i - 1], lengths[i], distance), 0.0, 1.0)
			return at(PATH[i - 1].lerp(PATH[i], ratio))
	return at(PATH.back())

func at(point: Vector2, height := 0.0) -> Vector3:
	return Vector3(point.x, height, point.y)

func make_trap(kind: String, index: int, tint: Color, tier: int) -> Node3D:
	var stand := Node3D.new()
	stand.name = "Trap_%d" % (index + 1)
	stand.position = at(PADS[index], 0.14)
	add_child(stand)
	var foot := _octagon(0.58, 0.26)
	_part(foot, Vector3.UP * 0.16, material(ROCK), stand)
	_part(_octagon(0.46, 0.28), Vector3.UP * 0.42, material(CAP), stand)
	_ring(Vector3.UP * 0.35, 0.41, 0.53, material(tint, 0.35), stand)
	var glow := material(tint, 0.49)
	var top := _part(_octagon(0.25 if kind == "arc" else 0.39, 0.48),
		Vector3.UP * (0.81 if kind in ["bolt", "arc"] else 0.65), glow, stand)
	top.rotation.z = 0.29 if kind == "arc" else 0.0
	if kind == "bolt":
		for side: float in [-1.0, 1.0]:
			var stem := _part(_small_box(Vector3(0.19, 0.14, 0.81)),
				Vector3(side * 0.24, 0.87, -0.21), glow, stand)
			stem.rotation.y = -side * 0.15
	elif kind == "frost":
		_ring(Vector3.UP * 0.84, 0.39, 0.57, glow, stand)
	elif kind == "blast":
		_part(_small_box(Vector3(0.57, 0.25, 0.49)), Vector3(0, 0.70, -0.24), glow, stand)
	else:
		for side: float in [-1.0, 1.0]:
			_part(_small_box(Vector3(0.12, 0.46, 0.12)), Vector3(side * 0.42, 0.72, 0), glow, stand)
	for level in range(1, tier):
		_ring(Vector3.UP * (0.98 + level * 0.14), 0.29, 0.36, glow, stand)
	return stand

func make_enemy(tint: Color, amount: float) -> Node3D:
	var drone := Node3D.new()
	drone.name = "PathDrone"
	drone.scale = Vector3.ONE * amount
	add_child(drone)
	var shell := material(tint)
	var casing := material(Color("#384759"))
	var light := material(tint.lightened(0.35), 0.9)
	_part(_octagon(0.49, 0.47), Vector3.UP * 0.58, casing, drone)
	_part(_octagon(0.44, 0.32), Vector3.UP * 0.87, shell, drone)
	_part(_small_box(Vector3(0.51, 0.15, 0.12)), Vector3(0, 0.80, -0.41), light, drone)
	for side: float in [-1.0, 1.0]:
		_part(_octagon(0.22, 0.19), Vector3(side * 0.51, 0.55, 0.02), shell, drone)
		_part(_small_box(Vector3(0.19, 0.31, 0.57)), Vector3(side * 0.34, 0.27, 0.02), casing, drone)
	_ring(Vector3.UP * 0.15, 0.31, 0.44, light, drone)
	return drone

func trace(from: Vector3, to: Vector3, tint: Color) -> void:
	if from.distance_squared_to(to) <= 0.02:
		return
	var beam := _part(_ray, (from + to) * 0.5, material(tint, 0.87))
	beam.quaternion = Quaternion(Vector3.UP, (to - from).normalized())
	beam.scale.y = from.distance_to(to)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_tree().create_timer(0.12).timeout.connect(beam.queue_free)
	burst(to, tint, 0.37)

func burst(position_3d: Vector3, tint: Color, radius: float) -> void:
	var spark := _part(_bubble, position_3d, material(tint, 0.72))
	spark.scale = Vector3.ONE * radius
	spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var animation := create_tween()
	animation.tween_property(spark, "scale", Vector3.ZERO, 0.22)
	animation.tween_callback(spark.queue_free)

func title_3d(caption: String, position_3d: Vector3, tint: Color, points: int, parent: Node3D = null) -> Label3D:
	var label_3d := Label3D.new()
	label_3d.font = preload("res://assets/ui_font.ttc")
	label_3d.text = caption
	label_3d.font_size = points
	label_3d.outline_size = 6
	label_3d.modulate = tint
	label_3d.pixel_size = 0.008
	label_3d.position = position_3d
	label_3d.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	var holder := parent if parent else self
	holder.add_child(label_3d)
	return label_3d

func _gate() -> void:
	var entry := at(PATH[0])
	for side: float in [-1.0, 1.0]:
		var base := entry + Vector3.RIGHT * side * 2.13
		_box(base + Vector3.UP * 1.58, Vector3(0.73, 3.16, 0.80), ROCK)
		_box(base + Vector3(0, 1.80, 0.44), Vector3(0.26, 1.88, 0.10), AMBER)
	_box(entry + Vector3.UP * 3.34, Vector3(5.06, 0.48, 1.08), ROCK)
	_box(entry + Vector3(0, 3.62, 0), Vector3(5.12, 0.13, 1.12), JADE)
	title_3d("机械军团入口", entry + Vector3.UP * 4.15, Color("#ffd1a5"), 33)

func _lantern(base: Vector3) -> void:
	_box(base + Vector3.UP * 0.87, Vector3(0.81, 1.75, 0.81), ROCK)
	_box(base + Vector3.UP * 1.77, Vector3(0.68, 0.27, 0.68), JADE)
	_box(base + Vector3.UP * 1.97, Vector3(0.91, 0.14, 0.91), CAP)

func _tree(position_3d: Vector3) -> void:
	_box(position_3d + Vector3.UP * 1.22, Vector3(0.28, 2.54, 0.28), Color("#886b64"))
	var leaves := _octagon(1.24, 2.33, 0.17)
	_part(leaves, position_3d + Vector3.UP * 2.66, material(Color("#587d78")))
	_part(_octagon(0.94, 1.63, 0.07), position_3d + Vector3.UP * 3.45, material(Color("#86a68b")))
	_box(position_3d + Vector3.UP * 0.10, Vector3(1.81, 0.20, 1.81), CAP, PI * 0.25)

func _foothills() -> void:
	_box(Vector3(0, -2.35, 0), Vector3(235, 0.35, 220), Color("#58747f"))
	var hill := SphereMesh.new()
	hill.radial_segments = 10
	hill.rings = 5
	for i in 12:
		var angle := float(i) * TAU / 12.0
		var foot := Vector3(cos(angle) * 55.0, -4.4, sin(angle) * 51.0)
		var ridge := _part(hill, foot, material(Color("#61848d").darkened(float(i % 3) * 0.09)))
		ridge.scale = Vector3(31.3, 9.4 + (i % 4) * 2.1, 24.1)
		ridge.rotation.y = angle
		for side: float in [-1.0, 1.0]:
			var tree_point := Vector3(cos(angle + side * 0.10) * 34.0, -2.2, sin(angle + side * 0.10) * 31.0)
			var crown := _part(_octagon(1.45, 4.3 + float(i % 3), 0.15), tree_point + Vector3.UP * 2.8, material(Color("#41696f")))
			crown.rotation.y = angle * 0.6

func _sky() -> void:
	var environment := WorldEnvironment.new()
	var look := Environment.new()
	var sky := Sky.new()
	var clouds := ProceduralSkyMaterial.new()
	clouds.sky_top_color = Color("#445e8e")
	clouds.sky_horizon_color = Color("#edbbac")
	clouds.ground_horizon_color = Color("#bda8bc")
	sky.sky_material = clouds
	look.sky = sky
	look.background_mode = Environment.BG_SKY
	look.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	look.ambient_light_color = Color("#c0d6ec")
	look.ambient_light_energy = 0.58
	look.fog_enabled = true
	look.fog_light_color = Color("#abafc5")
	look.fog_density = 0.0049
	look.fog_sky_affect = 0.12
	environment.environment = look
	add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-49, -54, 0)
	sun.light_color = Color("#ffdbb5")
	sun.light_energy = 0.84
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 72
	add_child(sun)

func _collider(center: Vector3, dimensions: Vector3) -> void:
	var body := StaticBody3D.new()
	body.position = center
	var block := BoxShape3D.new()
	block.size = dimensions
	var collision := CollisionShape3D.new()
	collision.shape = block
	body.add_child(collision)
	add_child(body)

func _box(point: Vector3, dimensions: Vector3, tint: Color, angle := 0.0) -> void:
	if not _solid.has(tint):
		_solid[tint] = []
	var basis := Basis(Vector3.UP, angle).scaled_local(dimensions)
	_solid[tint].append(Transform3D(basis, point))

func _flush() -> void:
	var cube := _small_box(Vector3.ONE)
	for tint: Color in _solid:
		var poses: Array = _solid[tint]
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = cube
		batch.instance_count = poses.size()
		for i in poses.size():
			batch.set_instance_transform(i, poses[i])
		var group := MultiMeshInstance3D.new()
		group.multimesh = batch
		group.material_override = material(tint, 0.35 if tint == JADE else 0.0)
		add_child(group)
	_solid.clear()

func _ring(position_3d: Vector3, inside: float, outside: float, surface: Material, parent: Node3D = null) -> MeshInstance3D:
	var ring := TorusMesh.new()
	ring.inner_radius = inside
	ring.outer_radius = outside
	ring.rings = 18
	ring.ring_segments = 6
	return _part(ring, position_3d, surface, parent)

func _part(mesh: Mesh, position_3d: Vector3, surface: Material, parent: Node3D = null) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.position = position_3d
	piece.material_override = surface
	var holder := parent if parent else self
	holder.add_child(piece)
	return piece

func _octagon(radius: float, height: float, peak := -1.0) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = radius
	mesh.top_radius = radius if peak < 0 else peak
	mesh.height = height
	mesh.radial_segments = 8
	return mesh

func _small_box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh

func material(tint: Color, glow := 0.0) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = tint
	paint.roughness = 0.72
	if glow > 0.0:
		paint.emission_enabled = true
		paint.emission = tint
		paint.emission_energy_multiplier = glow
	return paint
